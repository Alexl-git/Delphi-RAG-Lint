unit DLT.T4fs14.GenericTypeRefRefs;

/// <summary>Generic type instantiations emit refs: TList&lt;Integer&gt; / TDictionary&lt;string, Boolean&gt; give a type_use for the base type and for the type ARGUMENTS of a declaration (anchored on the declaration line), a read for the construction site and a member-access Create whose receiver_text keeps the type arguments verbatim, exactly like the non-generic TStringList control; the type PARAMETER declaration TBox&lt;T&gt; emits no type_use / read for T (over-capture guard); `query type-usage --json` reports TStringList, TList and TDictionary as referenced=true.</summary>
/// <remarks>Twin of run_generic_typeref_refs.ps1: 20 checks (the three referenced=true checks run only when the JSON parsed, as the runner), one test case each, same conditions. The runner read the refs table through the engine's sqlite3.dll; the twin uses FireDAC SQLite (DLT.T4fs14.Common TT14Db) and parses the verb's JSON with System.JSON. type-usage is read from stdout only. Category t4fs14.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_generic_typeref_refs.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs14')]
  TDLT4fs14GenericTypeRefRefsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the runner.</summary>
    /// <param name="pId">Check label.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1GenericRefsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  System.RegularExpressions,
  DLT.T4f.Common,
  DLT.T4fs14.Common;

const
  IdIdx = 'index exits 0';
  IdC1 = 'control: type_use TStringList at its declaration';
  IdC2 = 'control: read TStringList at the construction site';
  IdC3 = 'control: member-access Create with receiver_text=TStringList';
  IdG1 = 'field decl FMap: TDictionary<string, Boolean> emits type_use TDictionary';
  IdG2 = 'local decl L: TList<Integer> emits type_use TList';
  IdG3 = 'construction TList<Integer>.Create emits read TList';
  IdG4 = 'construction emits member-access Create whose receiver_text names TList';
  IdG5 = 'that receiver_text keeps its type arguments verbatim';
  IdLookup = 'fixture line lookup resolved';
  IdA1 = 'TDictionary<string, Boolean> emits type_use Boolean ON THE DECLARATION LINE (11)';
  IdA2 = 'TList<Integer> emits type_use Integer ON THE DECLARATION LINE (26)';
  IdN1 = 'TBox<T> = class emits ZERO type_use rows for T';
  IdN2 = 'TBox<T> = class emits ZERO read rows for T';
  IdN3 = 'the TBox declaration name is not itself a type_use';
  IdTuExit = 'query type-usage exits 0';
  IdTuParse = 'query type-usage --json parses';
  IdTuStr = 'query type-usage reports TStringList as referenced=true';
  IdTuList = 'query type-usage reports TList as referenced=true';
  IdTuDict = 'query type-usage reports TDictionary as referenced=true';
  TypeUsageNames = 'TList,TDictionary,TStringList';
  MaxTBoxLine = 9;
  UBody =
    'unit u;'#10#10'interface'#10#10'uses'#10'  System.Generics.Collections, System.Classes;'#10#10'type'#10'  TBox<T> = class'#10'  private'#10'    FMap: TDictionary<string, Boolean>;'#10 +
    '  public'#10'    procedure Go;'#10'  end;'#10#10'procedure Q;'#10#10'implementation'#10#10'procedure TBox<T>.Go;'#10'begin'#10'end;'#10#10'procedure Q;'#10'var'#10'  L: TList<Integer>;'#10 +
    '  P: TStringList;'#10'begin'#10'  L := TList<Integer>.Create;'#10'  P := TStringList.Create;'#10'  L.Free;'#10'  P.Free;'#10'end;'#10#10'end.'#10;

type
  TRefRow = record
    Name, Kind, RecvText: string;
    Line: Integer;
  end;

function GetRefs(const pDb, pName, pKind: string): TArray<TRefRow>;
begin
  Result:= nil;
  for var Row: TArray<string> in TT14Db.Rows(pDb, 'SELECT name_text, kind, start_line, COALESCE(receiver_text,'''') FROM refs WHERE name_text = ' + TT14Db.Q(pName) +
      ' AND kind = ' + TT14Db.Q(pKind) + ' ORDER BY start_line') do
  begin
    var R: TRefRow;
    R.Name:= Row[0];
    R.Kind:= Row[1];
    R.Line:= StrToInt(Row[2]);
    R.RecvText:= Row[3];
    Result:= Result + [R];
  end;
end;

function Dump(const pRows: TArray<TRefRow>): string;
begin
  Result:= 'rows=';
  for var R: TRefRow in pRows do Result:= Result + R.Name + '/' + R.Kind + '/' + IntToStr(R.Line) + '/' + R.RecvText + ' ';
end;

function LineOf(const pPattern: string): Integer;
begin
  var Lines: TArray<string>:= UBody.Split([#10]);
  for var I: Integer:= 0 to High(Lines) do
    if TRegEx.IsMatch(Lines[I], pPattern, [roIgnoreCase]) then Exit(I + 1);
  Result:= -1;
end;

function OnLine(const pRows: TArray<TRefRow>; pLine: Integer): Integer;
begin
  Result:= 0;
  for var R: TRefRow in pRows do
    if R.Line = pLine then Inc(Result);
end;

procedure TDLT4fs14GenericTypeRefRefsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs14-generic');
  try
    var Work: string:= Fx.P('fixture');
    Fx.Put('fixture\u.pas', UBody);
    var Db: string:= TT4fDb.Guard(Fx.P('genrefs.sqlite'));
    var Idx: TC4Res:= Fx.Run(['index', Work, '--db', Db]);
    FRec.Add(IdIdx, Idx.Code = 0, 'exit=' + IntToStr(Idx.Code) + '; ' + Idx.Out);

    // (A) POSITIVE CONTROL -- non-generic TStringList
    var C1: TArray<TRefRow>:= GetRefs(Db, 'TStringList', 'type_use');
    FRec.Add(IdC1, Length(C1) >= 1, Dump(C1));
    var C2: TArray<TRefRow>:= GetRefs(Db, 'TStringList', 'read');
    FRec.Add(IdC2, Length(C2) >= 1, Dump(C2));
    var C3: TArray<TRefRow>:= nil;
    for var R: TRefRow in GetRefs(Db, 'Create', 'member-access') do
      if SameText(R.RecvText, 'TStringList') then C3:= C3 + [R];
    FRec.Add(IdC3, Length(C3) >= 1, Dump(C3));

    // (B) generic instantiations emit the SAME refs as the non-generic control
    var G1: TArray<TRefRow>:= GetRefs(Db, 'TDictionary', 'type_use');
    FRec.Add(IdG1, Length(G1) >= 1, Dump(G1));  // dl:ok duplicate-code@d5d3 -- REVIEWED 2026-12-09 DTEST4F: reviewed
    var G2: TArray<TRefRow>:= GetRefs(Db, 'TList', 'type_use');
    FRec.Add(IdG2, Length(G2) >= 1, Dump(G2));
    var G3: TArray<TRefRow>:= GetRefs(Db, 'TList', 'read');
    FRec.Add(IdG3, Length(G3) >= 1, Dump(G3));
    var G4: TArray<TRefRow>:= nil;
    for var R: TRefRow in GetRefs(Db, 'Create', 'member-access') do
      if TRegEx.IsMatch(R.RecvText, '^TList\b', [roIgnoreCase]) then G4:= G4 + [R];
    FRec.Add(IdG4, Length(G4) >= 1, Dump(G4));
    FRec.Add(IdG5, (Length(G4) >= 1) and SameText(G4[0].RecvText, 'TList<Integer>'), Dump(G4));

    // (B2) type ARGUMENTS of a DECLARATION, anchored to the declaration line
    var DeclFieldLine: Integer:= LineOf('FMap:\s+TDictionary');
    var DeclLocalLine: Integer:= LineOf('L:\s+TList');  // dl:ok hardcoded-absolute-path@96f2 -- REVIEWED 2026-12-09 DTEST4F: fixture string handed to the engine, never touches the file system
    FRec.Add(IdLookup, (DeclFieldLine > 0) and (DeclLocalLine > 0), 'field=' + IntToStr(DeclFieldLine) + ' local=' + IntToStr(DeclLocalLine));
    var A1: TArray<TRefRow>:= GetRefs(Db, 'Boolean', 'type_use');
    FRec.Add(IdA1, OnLine(A1, DeclFieldLine) >= 1, Dump(A1));
    var A2: TArray<TRefRow>:= GetRefs(Db, 'Integer', 'type_use');
    FRec.Add(IdA2, OnLine(A2, DeclLocalLine) >= 1, Dump(A2));

    // (C) OVER-CAPTURE NEGATIVES
    var N1: TArray<TRefRow>:= GetRefs(Db, 'T', 'type_use');
    FRec.Add(IdN1, Length(N1) = 0, Dump(N1));
    var N2: TArray<TRefRow>:= GetRefs(Db, 'T', 'read');
    FRec.Add(IdN2, Length(N2) = 0, Dump(N2));
    var N3: Integer:= 0;
    for var R: TRefRow in GetRefs(Db, 'TBox', 'type_use') do
      if R.Line <= MaxTBoxLine then Inc(N3);
    FRec.Add(IdN3, N3 = 0, 'rows=' + IntToStr(N3));

    // (D) the consumer surfaces see it
    Fx.OutOnly:= True;
    var Tu: TC4Res:= Fx.Run(['query', 'type-usage', '--in', Fx.P('fixture\u.pas'), '--names', TypeUsageNames, '--db', Db, '--json']);
    FRec.Add(IdTuExit, Tu.Code = 0, 'exit=' + IntToStr(Tu.Code));
    var Parsed: TJSONValue:= TJSONObject.ParseJSONValue(Tu.Out.Trim);
    try
      FRec.Add(IdTuParse, Parsed <> nil, 'raw=' + Tu.Out);
      if Parsed <> nil then
      begin
        var Check: TProc<string, string>:= procedure(pName, pId: string)
          begin
            var Hits: Integer:= 0;
            var Flag: Boolean:= False;
            if Parsed is TJSONArray then
              for var E: TJSONValue in TJSONArray(Parsed) do
                if (E is TJSONObject) and SameText(TJSONObject(E).GetValue<string>('name', ''), pName) then
                begin
                  Inc(Hits);
                  Flag:= TJSONObject(E).GetValue<Boolean>('referenced', False);
                end;
            FRec.Add(pId, (Hits = 1) and Flag, 'name=' + pName + ' rows=' + IntToStr(Hits));
          end;
        Check('TStringList', IdTuStr);
        Check('TList', IdTuList);
        Check('TDictionary', IdTuDict);
      end;
    finally
      Parsed.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs14GenericTypeRefRefsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs14GenericTypeRefRefsTest.T1GenericRefsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1GenericRefsCheck', [IdIdx, IdC1, IdC2, IdC3, IdG1, IdG2, IdG3, IdG4, IdG5, IdLookup, IdA1, IdA2, IdN1, IdN2, IdN3, IdTuExit, IdTuParse, IdTuStr, IdTuList, IdTuDict]);
  TDUnitX.RegisterTestFixture(TDLT4fs14GenericTypeRefRefsTest);

end.
