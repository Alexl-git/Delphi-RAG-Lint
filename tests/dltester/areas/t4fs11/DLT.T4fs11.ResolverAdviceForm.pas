unit DLT.T4fs11.ResolverAdviceForm;

/// <summary>Twin of run_resolver_advice_names_project_form.ps1: the resolver-staleness advice (the `info --json` remedy and the stderr note every read verb prints) names the refresh form that is right for the database it is printed about: `index --project ... --resolve-only` for a project DB, `index &lt;dir&gt; ... --resolve-only` for a library (folder) DB, and the advised project command actually runs and clears the owed verdict.</summary>
/// <remarks>Twin of run_resolver_advice_names_project_form.ps1. 12 checks as the runner, same order and conditions. The runner plants the old resolver stamp through tests\DlSqlite.ps1; the twin does the same UPDATE through FireDAC on its own scratch DB (TT4fDb.Guard). Hermetic: a project fixture and a folder fixture, never a real DB. Category t4fs11.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_resolver_advice_names_project_form.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs11')]
  TDLT4fs11ResolverAdviceFormTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check label.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1ResolverAdviceCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.RegularExpressions,
  FireDAC.Comp.Client,
  FireDAC.Stan.Def,
  FireDAC.Stan.Async,
  FireDAC.Phys.SQLite,
  FireDAC.Stan.Param,
  FireDAC.DApt,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  IdBuilt = 'V both fixture indexes were built';
  IdPVerdict = 'V project DB: info says resolve-owed';
  IdT1 = 'T1 project DB: info remedy names `index --project`';
  IdT1b = 'T1b project DB: info remedy never names `index <dir>`';
  IdT1c = 'T1c project DB: info remedy names the real DB path';
  IdPNote = 'V project DB: the stderr resolver note fires';
  IdT2 = 'T2 project DB: the stderr note names `index --project ... --resolve-only`';
  IdT2b = 'T2b project DB: the stderr note never names `index <dir>`';
  IdP1 = 'P1 CONTROL library DB: info remedy keeps the `<dir>` form';
  IdP1b = 'P1b CONTROL library DB: the stderr note keeps the `<dir>` form';
  IdP2 = 'P2 the advised project command exits 0';
  IdP2b = 'P2b and clears the owed verdict';
  NoteMarker = 'resolver: edges were derived';
  UnitText = 'unit uA;'#10'interface'#10'procedure Go;'#10'implementation'#10'procedure Go;'#10'begin'#10'end;'#10'end.'#10;
  DprText = 'program App;'#10'uses'#10'  uA in ''uA.pas'';'#10'begin'#10'end.'#10;

type
  TInfoRow = record
    Found: Boolean;
    Verdict: string;
    Remedy: string;
    Stamp: string;
  end;

function InfoRow(pFx: TC4Fx; const pDb: string): TInfoRow;
begin
  Result:= Default(TInfoRow);
  var Raw: string:= TT3.Go(pFx, ['info', '--json', '--db', pDb]).StdOut;
  var I: Integer:= Raw.IndexOf('{');
  if I < 0 then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(Raw.Substring(I));
  try
    var Arr: TJSONValue:= (if J = nil then nil else J.FindValue('indexes'));
    if (Arr is TJSONArray) and (TJSONArray(Arr).Count > 0) then
    begin
      Result.Found:= True;
      Result.Verdict:= C4Str(TJSONArray(Arr).Items[0], 'verdict');
      Result.Remedy:= C4Str(TJSONArray(Arr).Items[0], 'remedy');
      Result.Stamp:= C4Str(TJSONArray(Arr).Items[0], 'resolver_fingerprint');
    end;
  finally
    J.Free;
  end;
end;

procedure PlantOldResolver(pFx: TC4Fx; const pDb: string);
begin
  var Stamp: string:= InfoRow(pFx, pDb).Stamp;
  if not TRegEx.IsMatch(Stamp, '^r=[^;]+;') then
    raise EInvalidOpException.Create('FIXTURE: unexpected resolver stamp ''' + Stamp + ''' on ' + pDb);
  var Old: string:= TRegEx.Replace(Stamp, '^r=[^;]+;', 'r=0.0.1-alpha;');
  var C: TFDConnection:= TFDConnection.Create(nil);
  try
    C.DriverName:= 'SQLite';
    C.Params.Values['Database']:= TT4fDb.Guard(pDb);
    C.LoginPrompt:= False;
    C.Open;
    C.ExecSQL('UPDATE schema_meta SET value=:v WHERE key=''resolver_fingerprint''', [Old]);
  finally
    C.Free;
  end;
end;

{ The line(s) of a read verb's stderr (and stdout) that carry the resolver note, joined by a space. }
function NoteLine(pFx: TC4Fx; const pDb: string): string;
begin
  var All: string:= TT3.Go(pFx, ['query', '--name', 'Go', '--db', pDb]).Both;
  Result:= '';
  for var Ln: string in All.Replace(#13, '').Split([#10]) do
    if TRegEx.IsMatch(Ln, NoteMarker, [roIgnoreCase]) then
      Result:= Result + (if Result = '' then '' else ' ') + Ln;
end;

function Like(const pText, pPattern: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPattern, [roIgnoreCase]);
end;

procedure TDLT4fs11ResolverAdviceFormTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs11-resolveradvice');
  try
    Fx.Put('proj\uA.pas', UnitText);
    Fx.Put('lib\uA.pas', UnitText);
    Fx.Put('proj\App.dpr', DprText);
    TDirectory.CreateDirectory(Fx.P('proj\_D-RAG'));
    var Dpr: string:= Fx.P('proj\App.dpr');
    var DbP: string:= TT4fDb.Guard(Fx.P('proj\_D-RAG\App.sqlite'));
    var DbL: string:= TT4fDb.Guard(Fx.P('Lib.sqlite'));

    TT3.Go(Fx, ['index', '--project', Dpr, '--db', DbP]);
    TT3.Go(Fx, ['index', Fx.P('lib'), '--db', DbL]);
    FRec.Add(IdBuilt, TFile.Exists(DbP) and TFile.Exists(DbL), DbP);

    PlantOldResolver(Fx, DbP);
    PlantOldResolver(Fx, DbL);

    // project DB
    var Pr: TInfoRow:= InfoRow(Fx, DbP);
    FRec.Add(IdPVerdict, Pr.Found and (Pr.Verdict = 'resolve-owed'), 'verdict=''' + Pr.Verdict + '''');
    FRec.Add(IdT1, Like(Pr.Remedy, 'index --project '), 'remedy=''' + Pr.Remedy + '''');
    FRec.Add(IdT1b, not Like(Pr.Remedy, 'index <dir>'), 'remedy=''' + Pr.Remedy + '''');
    FRec.Add(IdT1c, Like(Pr.Remedy, TRegEx.Escape(DbP)), 'remedy=''' + Pr.Remedy + '''');
    var PLine: string:= NoteLine(Fx, DbP);
    FRec.Add(IdPNote, PLine <> '', 'no resolver note on the project DB');
    FRec.Add(IdT2, Like(PLine, 'index --project .*--resolve-only'), PLine);
    FRec.Add(IdT2b, not Like(PLine, 'index <dir>'), PLine);

    // library DB (control)
    var Lr: TInfoRow:= InfoRow(Fx, DbL);
    FRec.Add(IdP1, Like(Lr.Remedy, 'index <dir> .*--resolve-only'), 'remedy=''' + Lr.Remedy + '''');
    var LLine: string:= NoteLine(Fx, DbL);
    FRec.Add(IdP1b, Like(LLine, 'index <dir> .*--resolve-only'), LLine);

    // the advice runs
    var Rc: Integer:= TT3.Go(Fx, ['index', '--project', Dpr, '--db', DbP, '--resolve-only']).ExitCode;
    FRec.Add(IdP2, Rc = 0, 'exit=' + IntToStr(Rc));
    var After: TInfoRow:= InfoRow(Fx, DbP);
    FRec.Add(IdP2b, After.Found and (After.Verdict = 'current'), 'verdict=''' + After.Verdict + '''');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs11ResolverAdviceFormTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs11ResolverAdviceFormTest.T1ResolverAdviceCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ResolverAdviceCheck', [IdBuilt, IdPVerdict, IdT1, IdT1b, IdT1c, IdPNote, IdT2, IdT2b, IdP1, IdP1b, IdP2, IdP2b]);
  TDUnitX.RegisterTestFixture(TDLT4fs11ResolverAdviceFormTest);

end.
