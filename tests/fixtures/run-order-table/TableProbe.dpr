program TableProbe;

{ Reads its own table of units while it runs. System.InitUnits calls the entries from the first to the last, System.FinalizeUnits from the
  last to the first. Writes "slot <unit>" for every entry, then puts its own procedures into the entries of SysInit, System and RtMark and
  writes "final <unit>" when they are called. Needs its map file beside it. }

{$APPTYPE CONSOLE}

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.Generics.Collections, RtMark in 'RtMark.pas';

type
  TImage = record
    Base: PByte;
    Size: NativeUInt;
    Sections: TArray<NativeUInt>;
    procedure Read;
    function Holds(pAddress: Pointer; pBytes: NativeUInt): Boolean;
  end;

procedure Say(const pLine: AnsiString);
var
  Done: DWORD;
begin
  WriteFile(GetStdHandle(STD_OUTPUT_HANDLE), PAnsiChar(pLine)^, Length(pLine), Done, nil);
end;

procedure FinalOfSysInit;
begin
  Say('final SysInit'#13#10);
end;

procedure FinalOfSystem;
begin
  Say('final System'#13#10);
end;

procedure FinalOfMark;
begin
  Say('final RtMark'#13#10);
end;

procedure TImage.Read;
begin
  Base:= PByte(HInstance);
  var Head: PImageNtHeaders:= PImageNtHeaders(Base + PImageDosHeader(Base)._lfanew);
  Size:= Head.OptionalHeader.SizeOfImage;
  var Section: PImageSectionHeader:= PImageSectionHeader(PByte(@Head.OptionalHeader) + Head.FileHeader.SizeOfOptionalHeader);
  for var I: Integer:= 1 to Head.FileHeader.NumberOfSections do
  begin
    Sections:= Sections + [Section.VirtualAddress];
    Inc(Section);
  end;
end;

function TImage.Holds(pAddress: Pointer; pBytes: NativeUInt): Boolean;
begin
  var At: NativeUInt:= NativeUInt(pAddress);
  if (At < NativeUInt(Base)) or (At + pBytes > NativeUInt(Base) + Size) then Exit(False);
  var Info: TMemoryBasicInformation;
  Result:= (VirtualQuery(pAddress, Info, SizeOf(Info)) > 0) and (Info.State = MEM_COMMIT) and (Info.Protect and (PAGE_NOACCESS or PAGE_GUARD) = 0);
end;

{ The address of "Unit.Finalization" and of "Unit.Unit" (the initialization) to the unit. }
procedure ReadMap(const pImage: TImage; pNames: TDictionary<Pointer, string>);
const
  ENDING = '.Finalization';
begin
  var InPublics: Boolean:= False;
  var Lines: TStringList:= TStringList.Create;
  try
    Lines.LoadFromFile(ChangeFileExt(ParamStr(0), '.map'));
    for var Line: string in Lines do
    begin
      if Line.Contains('Publics by Value') then InPublics:= True;
      if not InPublics then Continue;
      var Parts: TArray<string>:= Line.Trim.Split([' '], TStringSplitOptions.ExcludeEmpty);
      if (Length(Parts) <> 2) or (Length(Parts[0]) <> 13) then Continue;
      var Name: string:= Parts[1];
      if Name.EndsWith(ENDING) then
        Name:= Name.Substring(0, Name.Length - ENDING.Length)
      else
      begin
        var Half: Integer:= Name.Length div 2;
        if (Name.Substring(Half, 1) <> '.') or (Name.Substring(0, Half) <> Name.Substring(Half + 1)) then Continue;
        Name:= Name.Substring(0, Half);
      end;
      var Section: Integer:= StrToInt('$' + Parts[0].Substring(0, 4));
      if Section <= Length(pImage.Sections) then
        pNames.TryAdd(pImage.Base + pImage.Sections[Section - 1] + NativeUInt(StrToInt64('$' + Parts[0].Substring(5))), Name);
    end;
  finally
    Lines.Free;
  end;
end;

{ The table: a count, and a pointer to as many entries, two of which are known addresses. }
function FindTable(const pImage: TImage; pNames: TDictionary<Pointer, string>): PackageInfo;
const
  FEWEST = 5;
  MOST = 5000;
begin
  Result:= nil;
  var At: PByte:= pImage.Base;
  while At < pImage.Base + pImage.Size - SizeOf(PackageInfoTable) do
  begin
    if NativeUInt(At) mod $1000 = 0 then
      while (At < pImage.Base + pImage.Size - $1000) and not pImage.Holds(At, $1000) do Inc(At, $1000);
    var Table: PackageInfo:= PackageInfo(At);
    Inc(At, SizeOf(Integer));
    if NativeUInt(Table) mod $1000 > $1000 - SizeOf(PackageInfoTable) then Continue;
    if (Table.UnitCount < FEWEST) or (Table.UnitCount > MOST) then Continue;
    if not pImage.Holds(Table.UnitInfo, Table.UnitCount * SizeOf(PackageUnitEntry)) then Continue;
    var Known: Integer:= 0;
    for var I: Integer:= 0 to Table.UnitCount - 1 do
      if pNames.ContainsKey(Table.UnitInfo[I].FInit) then Inc(Known);
    if Known >= FEWEST then Exit(Table);
  end;
end;

procedure Hook(pEntry: PPointer; pBy: Pointer);
var
  Old: DWORD;
begin
  Win32Check(VirtualProtect(pEntry, SizeOf(Pointer), PAGE_EXECUTE_READWRITE, Old));
  pEntry^:= pBy;
end;

procedure Run;
var
  Image: TImage;
  Name: string;
begin
  Image.Read;
  var Names: TDictionary<Pointer, string>:= TDictionary<Pointer, string>.Create;
  try
    ReadMap(Image, Names);
    var Table: PackageInfo:= FindTable(Image, Names);
    if Table = nil then raise Exception.Create('no table of units');
    for var I: Integer:= 0 to Table.UnitCount - 1 do
    begin
      if not Names.TryGetValue(Table.UnitInfo[I].FInit, Name) and not Names.TryGetValue(Table.UnitInfo[I].Init, Name) then Continue;
      Say(AnsiString('slot ' + Name + #13#10));
      if Name = 'SysInit' then Hook(@Table.UnitInfo[I].FInit, @FinalOfSysInit);
      if Name = 'System' then Hook(@Table.UnitInfo[I].FInit, @FinalOfSystem);
      if Name = 'RtMark' then Hook(@Table.UnitInfo[I].FInit, @FinalOfMark);
    end;
  finally
    Names.Free;
  end;
end;

begin
  try
    Run;
  except
    on E: Exception do Say(AnsiString('error ' + E.Message + #13#10));
  end;
end.
