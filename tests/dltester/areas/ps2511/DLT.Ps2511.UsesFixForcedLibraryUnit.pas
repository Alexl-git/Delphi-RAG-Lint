unit DLT.Ps2511.UsesFixForcedLibraryUnit;

/// <summary>Twin of run_uses_fix_forced_library_unit.ps1: `uses-fix --only &lt;LibraryUnit&gt;` acts on a unit that is NOT in the project index (owner request 2026-10-13, ORM3 COMMON\BASICS.PAS) and decides it by compiling: no initialization section -> REMOVE, else (or when removal does not compile) MOVE to the implementation; a unit the interface needs is skipped; a name not in the uses clause stays unmatched; `--apply` really writes (backup, applied).</summary>
/// <remarks>Same 14 checks as the runner, in its order: fixture indexed, P1, R1, R2, S1, I1, C1, U1, X1, W1 .. W5. The fixture really compiles against the RTL/VCL of RAD Studio (uses-fix runs dcc64), and needs a platform library DB: DL_PS2511_LIBDB = a private COPY of library-Win64-D13.sqlite (the runner's -LibDb default is the real file; a twin never opens that one, and a missing input SKIPs, as the runner's "FATAL: library index not found" cannot be reproduced without it). Spawned hermetic engine (no machine manifest). Category ps2511.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_uses_fix_forced_library_unit.ps1 twin.</summary>
  [TestFixture]
  [Category('ps2511')]
  TDLPs2511UsesFixForcedLibraryUnitTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure TPs2511UsesFixForcedLibraryUnitCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  DLT.Paths,
  DLT.WorkDir,
  DLT.T3s1.Common,
  DLT.T4f.Common,
  DLT.T4fs12.H2Common;

const
  ENV_LIBDB = 'DL_PS2511_LIBDB';
  LAB_INDEXED = 'fixture indexed';
  LAB_P1 = 'P1 premise: with no --only, no library unit is a candidate';
  LAB_R1 = 'R1 an unused no-init library unit is a candidate (not unmatched)';
  LAB_R2 = 'R2 ... it is REMOVED, and the removal verified';
  LAB_S1 = 'S1 a no-init unit used only in the implementation is MOVED (its removal does not compile)';
  LAB_I1 = 'I1 a unit WITH an initialization section is moved, never removed';
  LAB_C1 = 'C1 an UNUSED unit with an initialization section is still not removed (moved instead)';
  LAB_U1 = 'U1 CONTROL: a unit the interface needs is skipped -- neither edit compiles';
  LAB_X1 = 'X1 CONTROL: a name that is not in the uses clause stays unmatched';
  LAB_W1 = 'W1 --apply reports applied=true';
  LAB_W2 = 'W2 ... the entry is commented out in the file';
  LAB_W3 = 'W3 ... no other entry was touched';
  LAB_W4 = 'W4 ... a .bak holds the original';
  LAB_W5 = 'W5 ... and the backup is named in the document';
  UNIT_REG = 'System.Win.Registry';
  UNIT_STR = 'System.StrUtils';
  UNIT_INI = 'System.IniFiles';
  UNIT_CTL = 'Vcl.Controls';
  UNIT_SYS = 'System.SysUtils';
  UNIT_NONE = 'System.NoSuchUnit';
  KIND_MOVE = 'move';
  STATUS_VERIFIED = 'verified';

type
  /// <summary>The fixture, the engine and the parsed documents of one run.</summary>
  TUf = class
  strict private
    FJson: TObjectList<TJSONValue>;
  public
    Exe: string;
    Lib: string;
    Work: string;
    UnitPath: string;
    Proj: string;
    Db: string;
    /// <summary>Creates the run.</summary>
    constructor Create;
    /// <summary>Frees every parsed document.</summary>
    destructor Destroy; override;
    /// <summary>The runner's RunJson: uses-fix with --remove-unused and the extra arguments; the document or nil.</summary>
    /// <param name="pExtra">Extra arguments.</param>
    /// <returns>The parsed document (owned by the run) or nil.</returns>
    function RunJson(const pExtra: array of string): TJSONObject;
  end;

constructor TUf.Create;
begin
  inherited Create;
  FJson:= TObjectList<TJSONValue>.Create(True);
end;

destructor TUf.Destroy;
begin
  FJson.Free;
  inherited Destroy;
end;

function TUf.RunJson(const pExtra: array of string): TJSONObject;
begin
  var Args: TArray<string>:= ['uses-fix', UnitPath, '--project', Proj, '--db', Db, '--library-db', Lib, '--platform', 'win64', '--remove-unused', '--format', 'json'];
  for var A: string in pExtra do
  begin
    Args:= Args + [A];
  end;
  var J: TJSONValue:= TH12.JsonOf(TH12.Out(Exe, Args, Work));
  Result:= nil;
  if J is TJSONObject then
  begin
    FJson.Add(J);
    Result:= TJSONObject(J);
  end
  else
  begin
    J.Free;  // dl:ok free-of-owned-item@0571 -- REVIEWED 2026-12-23 PS25-11: only a document that is NOT added to FJson is freed here
  end;
end;

/// <summary>The runner's ItemOf: the items of the document whose unit is pName.</summary>
function ItemsOf(pDoc: TJSONObject; const pName: string): TArray<TJSONObject>;
begin
  Result:= nil;
  var Arr: TJSONArray:= (if not Assigned(pDoc) then nil else pDoc.GetValue('items') as TJSONArray);
  if not Assigned(Arr) then
  begin
    Exit;
  end;
  for var V: TJSONValue in Arr do
  begin
    if (V is TJSONObject) and SameText(TH12.Str(V, 'unit'), pName) then
    begin
      Result:= Result + [TJSONObject(V)];
    end;
  end;
end;

/// <summary>Whether the document's unmatched array holds pName.</summary>
function Unmatched(pDoc: TJSONObject; const pName: string; out pList: string): Boolean;
begin
  Result:= False;
  pList:= '';
  var Arr: TJSONArray:= (if not Assigned(pDoc) then nil else pDoc.GetValue('unmatched') as TJSONArray);
  if not Assigned(Arr) then
  begin
    Exit;
  end;
  var Names: TArray<string>:= nil;
  for var V: TJSONValue in Arr do
  begin
    Names:= Names + [V.Value];
    if SameText(V.Value, pName) then
    begin
      Result:= True;
    end;
  end;
  pList:= string.Join(',', Names);
end;

/// <summary>The detail text of an item check: kind, status and reason.</summary>
function Say(const pItems: TArray<TJSONObject>): string;
begin
  if Length(pItems) = 0 then
  begin
    Exit('no item');
  end;
  Result:= 'kind=' + TH12.Str(pItems[0], 'kind') + ' status=' + TH12.Str(pItems[0], 'status') + ' reason=' + TH12.Str(pItems[0], 'reason');
end;

/// <summary>True when the single item of pName has this kind and status.</summary>
function Is1(const pItems: TArray<TJSONObject>; const pKind, pStatus: string): Boolean;
begin
  Result:= (Length(pItems) >= 1) and ((pKind = '') or SameText(TH12.Str(pItems[0], 'kind'), pKind)) and SameText(TH12.Str(pItems[0], 'status'), pStatus);
end;

/// <summary>The runner's fixture: uMain.pas, one entry per line, and a project that lists it.</summary>
procedure WriteFixture(pUf: TUf);
begin
  TH12.Ascii(pUf.UnitPath, 'unit uMain;'#10#10'interface'#10#10'uses'#10'  System.SysUtils,'#10'  System.Win.Registry,'#10'  System.StrUtils,'#10'  System.IniFiles,'#10'  Vcl.Controls,'#10'  System.Classes;'#10#10 +
    'type'#10'  TMain = class(TComponent)'#10'  private'#10'    FErr: Exception;'#10'  public'#10'    procedure Run(const S: string);'#10'  end;'#10#10'implementation'#10#10 +
    'procedure TMain.Run(const S: string);'#10'var'#10'  I: TIniFile;'#10'begin'#10'  I:= TIniFile.Create(ReverseString(S));'#10'  I.Free;'#10'end;'#10#10'end.'#10);
  TH12.Ascii(pUf.Proj, '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003">'#10'  <ItemGroup>'#10'    <DCCReference Include="uMain.pas"/>'#10'  </ItemGroup>'#10'</Project>'#10);
end;

procedure RunChecks(pRec: TC4Rec; pUf: TUf);
begin
  var Code: Integer;
  TH12.Both(pUf.Exe, ['index', ExtractFilePath(pUf.UnitPath).TrimRight(['\']), '--db', pUf.Db], pUf.Work, Code);
  pRec.Add(LAB_INDEXED, TFile.Exists(pUf.Db), pUf.Db);

  // PREMISE: the index-driven pass alone offers none of these -- they are not project files.
  var Plain: TJSONObject:= pUf.RunJson([]);
  var Libs: TArray<string>:= nil;
  var NLib: Integer:= 0;
  var Arr: TJSONArray:= (if not Assigned(Plain) then nil else Plain.GetValue('items') as TJSONArray);
  if Assigned(Arr) then
  begin
    for var V: TJSONValue in Arr do
    begin
      Libs:= Libs + [TH12.Str(V, 'unit')];
      if C4Rx(TH12.Str(V, 'unit'), '^(System|Vcl)\.') then
      begin
        Inc(NLib);
      end;
    end;
  end;
  pRec.Add(LAB_P1, Assigned(Plain) and (NLib = 0), 'items: ' + string.Join(', ', Libs));

  var R: TJSONObject:= pUf.RunJson(['--only', UNIT_REG]);
  var It: TArray<TJSONObject>:= ItemsOf(R, UNIT_REG);
  var List: string;
  var InUnmatched: Boolean:= Unmatched(R, UNIT_REG, List);
  pRec.Add(LAB_R1, (Length(It) = 1) and not InUnmatched, 'unmatched=' + List);
  pRec.Add(LAB_R2, Is1(It, 'remove', STATUS_VERIFIED), Say(It));

  It:= ItemsOf(pUf.RunJson(['--only', UNIT_STR]), UNIT_STR);
  pRec.Add(LAB_S1, Is1(It, KIND_MOVE, STATUS_VERIFIED), Say(It));
  It:= ItemsOf(pUf.RunJson(['--only', UNIT_INI]), UNIT_INI);
  pRec.Add(LAB_I1, Is1(It, KIND_MOVE, STATUS_VERIFIED), Say(It));
  It:= ItemsOf(pUf.RunJson(['--only', UNIT_CTL]), UNIT_CTL);
  pRec.Add(LAB_C1, Is1(It, KIND_MOVE, STATUS_VERIFIED), Say(It));
  It:= ItemsOf(pUf.RunJson(['--only', UNIT_SYS]), UNIT_SYS);
  pRec.Add(LAB_U1, (Length(It) = 1) and Is1(It, '', 'skipped'), Say(It));
  var X: TJSONObject:= pUf.RunJson(['--only', UNIT_NONE]);
  pRec.Add(LAB_X1, Unmatched(X, UNIT_NONE, List), 'unmatched=' + List);

  // --apply really writes, and says so.
  var W: TJSONObject:= pUf.RunJson(['--only', UNIT_REG, '--apply']);
  var After: string:= TFile.ReadAllText(pUf.UnitPath);
  var Applied: Boolean:= Assigned(W) and (W.GetValue('applied') is TJSONTrue);
  pRec.Add(LAB_W1, Applied, 'applied=' + (if not Assigned(W) then 'no document' else TH12.Str(W, 'applied')));
  pRec.Add(LAB_W2, C4Rx(After, '(?m)^\s*//\s*System\.Win\.Registry,'), After);
  pRec.Add(LAB_W3, C4Rx(After, '(?m)^\s*System\.StrUtils,') and C4Rx(After, '(?m)^\s*Vcl\.Controls,'), After);
  var Bak: string:= pUf.UnitPath + '.bak';
  pRec.Add(LAB_W4, TFile.Exists(Bak) and C4Rx(TFile.ReadAllText(Bak), '(?m)^\s*System\.Win\.Registry,'), Bak);
  var Backup: string:= (if not Assigned(W) then '' else TH12.Str(W, 'backup'));
  pRec.Add(LAB_W5, C4Rx(Backup, 'uMain\.pas\.bak$'), 'backup=' + Backup);
end;

procedure TDLPs2511UsesFixForcedLibraryUnitTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Lib: string:= GetEnvironmentVariable(ENV_LIBDB);
  if (Lib = '') or not TFile.Exists(Lib) then
  begin
    FSkip:= 'SKIP: ' + ENV_LIBDB + ' (a private COPY of library-Win64-D13.sqlite) is not set or not found';
    Exit;
  end;
  var Root: string:= TDLWorkDir.New('ps2511-usesfix');
  var Uf: TUf:= TUf.Create;
  try
    Uf.Lib:= Lib;
    Uf.Exe:= TT3.HermeticExe;
    Uf.Work:= TPath.Combine(Root, 'work');
    TDirectory.CreateDirectory(Uf.Work);
    var Src: string:= TPath.Combine(Root, 'src');
    TDirectory.CreateDirectory(Src);
    Uf.UnitPath:= TPath.Combine(Src, 'uMain.pas');
    Uf.Proj:= TPath.Combine(Src, 'App.dproj');
    Uf.Db:= TT4fDb.Guard(TPath.Combine(Root, 'uf.sqlite'));
    WriteFixture(Uf);
    RunChecks(FRec, Uf);
  finally
    Uf.Free;
    TDLWorkDir.Drop(Root);
  end;
end;

procedure TDLPs2511UsesFixForcedLibraryUnitTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLPs2511UsesFixForcedLibraryUnitTest.TPs2511UsesFixForcedLibraryUnitCheck(const pId: string);
begin
  if FSkip <> '' then
  begin
    Assert.Pass(FSkip);
  end;
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('TPs2511UsesFixForcedLibraryUnitCheck', [LAB_INDEXED, LAB_P1, LAB_R1, LAB_R2, LAB_S1, LAB_I1, LAB_C1, LAB_U1, LAB_X1, LAB_W1, LAB_W2, LAB_W3, LAB_W4, LAB_W5]);
  TDUnitX.RegisterTestFixture(TDLPs2511UsesFixForcedLibraryUnitTest);

end.
