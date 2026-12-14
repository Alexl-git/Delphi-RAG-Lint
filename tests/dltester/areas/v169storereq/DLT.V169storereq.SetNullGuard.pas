unit DLT.V169storereq.SetNullGuard;

/// <summary>1.69 lane STORE-REQ, row 150-IC-3 (request C:\TEMP\claude\lanes\v169\CLI168-B\STORE-REQUEST.md):
/// the 149 IC guard S1 (scoped calls pass == whole-DB pass) widened to EVERY ON DELETE SET NULL column a
/// re-emit can null -- refs.symbol_id / enclosing_symbol_id, call_edges.receiver_type_symbol_id,
/// unit_uses.target_file_id, type_helpers.target_symbol_id, member_accesses.accessor_symbol_id /
/// receiver_type_symbol_id, ref_subscript_types, ref_host_bindings, attributes, string_literals.</summary>
/// <remarks>Fixture tests\fixtures\v169\store-req\ic3 (+ five generated filler units). Base index, then
/// uIcEdit loses TIcThing.Bump and TIcThing.Val (both re-declared over uIcBase.TIcBase): the deleted symbols
/// null the SET NULL columns of uIcFar, a unit the edit does NOT re-parse, and their names now resolve to
/// the ancestor. The same edit is indexed twice from one base copy -- scoped (default) and whole
/// (DRAGLINT_NO_SCOPED_RESOLVE=1) -- and the dump setNullDump.sql.txt (each row keyed by file and
/// position, each id shown as the joined qualified name or &lt;null&gt;) must be identical. Positive controls
/// prove the edit really deleted symbols, the re-binding really moved, and each compared table holds a
/// cross-unit row. The engine is spawned (DLT.T3s1.Common; the environment switch). Category v169storereq.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Scoped == whole over every SET NULL column after a removal edit.</summary>
  [TestFixture]
  [Category('v169storereq')]
  TDLV169StoreReqSetNullGuardTest = class
  strict private
    FFx     : TC4Fx;
    FDir    : string;
    FScoped : string;
    FWhole  : string;
    FBase   : string;
    FOutS   : string;
    FOutW   : string;
    FDumpS  : string;
    FDumpW  : string;
    function Dump(const pDb: string): string;
    function IndexInto(const pDb: string; pWhole: Boolean): string;
  public
    /// <summary>Builds the base index, applies the removal edit, indexes it scoped and whole.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the work folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Control: the edited run took the SCOPED pass, the other the WHOLE-DB pass.</summary>
    [Test] procedure C1_PassKinds;
    /// <summary>Control: the base bound uIcFar's T.Bump to uIcEdit, the whole run binds it to uIcBase
    /// (the edit deleted the symbol the row pointed at, so its SET NULL column was nulled).</summary>
    [Test] procedure C2_RebindMoved;
    /// <summary>Control: each compared table has a row that names a symbol of ANOTHER unit.</summary>
    [Test] procedure C3_EveryTableCrossUnit;
    /// <summary>S1-wide: the scoped dump equals the whole-DB dump, row for row.</summary>
    [Test] procedure S1_ScopedEqualsWhole;
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.Variants,
  Winapi.Windows,
  DRagLint.Core.Interfaces,
  DRagLint.Storage.SQLite,
  FireDAC.Comp.Client,
  DLT.Paths,
  DLT.T3s1.Common;

const
  FIXTURE    = 'tests\fixtures\v169\store-req\ic3';
  ENV_WHOLE  = 'DRAGLINT_NO_SCOPED_RESOLVE';
  FILLERS    = 5;
  MTIME_GAP  = 2000;  { indexed_at has 1-second resolution }
  FILL_UNIT  = 'unit uFill%0:d;'#13#10#13#10'interface'#13#10#13#10'type'#13#10'  TFill%0:d = class'#13#10 +
    '  public'#13#10'    procedure Work%0:d;'#13#10'  end;'#13#10#13#10'implementation'#13#10#13#10 +
    'procedure TFill%0:d.Work%0:d;'#13#10'begin'#13#10'end;'#13#10#13#10'procedure Drive%0:d;'#13#10'var'#13#10 +
    '  F: TFill%0:d;'#13#10'begin'#13#10'  F := TFill%0:d.Create;'#13#10'  F.Work%0:d;'#13#10'end;'#13#10#13#10'end.';
  { the removal edit: TIcThing.Bump and TIcThing.Val go, TIcBase's stay }
  CUT_DECL = '    procedure Bump;'#13#10'    property Val: Integer read GetVal write FVal;'#13#10;
  CUT_BODY = 'procedure TIcThing.Bump;'#13#10'begin'#13#10'end;'#13#10#13#10;
  FAR_BUMP = 'CE|<S>\src\uIcFar.pas|21|11|Bump|%s|uIcEdit.TIcThing';

function TDLV169StoreReqSetNullGuardTest.IndexInto(const pDb: string; pWhole: Boolean): string;  // dl:ok boolean-flag-parameter@e148 -- REVIEWED 2026-12-13 STORE-REQ: the switch IS the experiment (scoped vs whole), two call sites
begin
  if pWhole then SetEnvironmentVariable(ENV_WHOLE, '1') else SetEnvironmentVariable(ENV_WHOLE, nil);
  try
    Result:= TT3.Go(FFx, ['index', TPath.Combine(FDir, 'src'), '--db', pDb, '--library-db', 'none']).Both;
  finally
    SetEnvironmentVariable(ENV_WHOLE, nil);
  end;
end;

function TDLV169StoreReqSetNullGuardTest.Dump(const pDb: string): string;
var
  Lines: TStringList;
begin
  var Sql: string:= TFile.ReadAllText(TDLPaths.Repo(FIXTURE + '\setNullDump.sql.txt'));
  var Store: ISymbolStore:= TSQLiteSymbolStore.Create(pDb, True);
  var Q:= (Store as TSQLiteSymbolStore).GetConnection;
  Lines:= TStringList.Create;
  try
    var DS: TFDQuery:= TFDQuery.Create(nil);
    try
      DS.Connection:= Q;
      DS.SQL.Text  := Sql;
      DS.Open;
      while not DS.Eof do
      begin
        Lines.Add(StringReplace(DS.Fields[0].AsString, FDir, '<S>', [rfReplaceAll, rfIgnoreCase]));
        DS.Next;
      end;
    finally
      DS.Free;
    end;
    Result:= Lines.Text;
  finally
    Lines.Free;
  end;
end;

procedure TDLV169StoreReqSetNullGuardTest.SetupFixture;
begin
  FFx := TC4Fx.Create('v169storereq-setnull');
  FDir:= FFx.Work;
  var Src: string:= TPath.Combine(FDir, 'src');
  TDirectory.CreateDirectory(Src);
  for var F: string in TDirectory.GetFiles(TDLPaths.Repo(FIXTURE), '*.pas') do
    TFile.Copy(F, TPath.Combine(Src, TPath.GetFileName(F)));
  for var N: Integer:= 1 to FILLERS do
    TFile.WriteAllText(TPath.Combine(Src, Format('uFill%d.pas', [N])), Format(FILL_UNIT, [N]), TEncoding.ASCII);
  FBase  := TPath.Combine(FDir, 'base.sqlite');
  FScoped:= TPath.Combine(FDir, 'scoped.sqlite');
  FWhole := TPath.Combine(FDir, 'whole.sqlite');
  IndexInto(FBase, False);
  Assert.IsTrue(TFile.Exists(FBase), 'base index built no DB');
  TFile.Copy(FBase, FScoped, True);
  TFile.Copy(FBase, FWhole, True);
  Sleep(MTIME_GAP);
  var EditPath: string:= TPath.Combine(Src, 'uIcEdit.pas');
  var Text: string:= TFile.ReadAllText(EditPath);
  Assert.IsTrue(Text.Contains(CUT_DECL) and Text.Contains(CUT_BODY), 'instrument: the edit text matches the fixture');
  TFile.WriteAllText(EditPath, Text.Replace(CUT_DECL, '').Replace(CUT_BODY, ''), TEncoding.ASCII);
  FOutS := IndexInto(FScoped, False);
  FOutW := IndexInto(FWhole, True);
  FDumpS:= Dump(FScoped);
  FDumpW:= Dump(FWhole);
end;

procedure TDLV169StoreReqSetNullGuardTest.TearDownFixture;
begin
  FFx.Free;
end;

procedure TDLV169StoreReqSetNullGuardTest.C1_PassKinds;
begin
  Assert.IsTrue(FOutS.Contains('starting SCOPED pass'), 'scoped run: ' + FOutS);
  Assert.IsTrue(FOutW.Contains('starting WHOLE-DB pass'), 'whole run: ' + FOutW);
end;

procedure TDLV169StoreReqSetNullGuardTest.C2_RebindMoved;
begin
  Assert.IsTrue(Dump(FBase).Contains(Format(FAR_BUMP, ['uIcEdit.TIcThing.Bump'])), 'base binds T.Bump to uIcEdit');
  Assert.IsTrue(FDumpW.Contains(Format(FAR_BUMP, ['uIcBase.TIcBase.Bump'])), 'whole re-binds it to uIcBase');
  Assert.IsFalse(FOutS.Contains('0 removed'), 'the edit deleted symbols: ' + FOutS);
end;

procedure TDLV169StoreReqSetNullGuardTest.C3_EveryTableCrossUnit;
begin
  for var Probe: string in ['RS|<S>\src\uIcFar.pas', 'CE|<S>\src\uIcFar.pas', 'UU|<S>\src\uIcUser.pas|uIcEdit|<S>',
    'TH|uIcUser.TIcThingHelper|TIcThing|uIcEdit.TIcThing', 'MA|<S>\src\uIcFar.pas', 'ST|<S>\src\uIcFar.pas',
    'AT|<S>\src\uIcUser.pas'] do
    Assert.IsTrue(FDumpW.Contains(Probe), 'no cross-unit row for ' + Probe);
end;

procedure TDLV169StoreReqSetNullGuardTest.S1_ScopedEqualsWhole;
begin
  Assert.AreEqual(FDumpW, FDumpS);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169StoreReqSetNullGuardTest);

end.
