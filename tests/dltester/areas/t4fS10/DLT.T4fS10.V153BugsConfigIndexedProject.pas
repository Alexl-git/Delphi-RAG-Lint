unit DLT.T4fS10.V153BugsConfigIndexedProject;

/// <summary>Twin of run_v153_BUGS_config_indexed_project.ps1 (1.53 lane BUGS): `lint-all --db &lt;copy&gt;` uses the lint config of the INDEXED project, not only a drag-lint-lint.json found beside the copy. C1 control on the original index; C2 a copy at an unrelated folder; C3 the copy with --project; C4 --config wins; C5 a config beside the copy wins; C6 --json is one parseable document with no note; C7 the project folder is gone: one stderr note naming --config and the DB folder; C8 the same under --json: no note; C9 a folder-scan index: no note; C10 a project without a config: no note; C11 the project setting lint.config follows the copy; C12 a package (.dpk) project.</summary>
/// <remarks>Twin of run_v153_BUGS_config_indexed_project.ps1. 14 checks, 1:1 with the runner (C11 and C12 print a control and a copy check each). Every engine call is a spawned process (stdout and stderr kept apart as the runner does) with cwd = a neutral scratch folder; the DB copies are scratch copies of scratch indexes. Category t4fS10.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v153_BUGS_config_indexed_project.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fS10')]
  TDLT4fS10V153BugsConfigIndexedProjectTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1S10BugsConfigCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  IdC1 = 'C1 control: the original index applies the repo config';
  IdC2 = 'C2 a copy of the index applies the same config';
  IdC3 = 'C3 a copy + --project finds the config above the project';
  IdC4 = 'C4 control: --config wins';
  IdC5 = 'C5 control: a config beside the copy wins';
  IdC6 = 'C6 --json on the copy: parseable, the rule is there, no note';
  IdC7 = 'C7 project folder gone: one stderr note, naming --config and the DB folder';
  IdC8 = 'C8 the same under --json: no note';
  IdC9 = 'C9 control: folder-scan index: no note';
  IdC10 = 'C10 control: project exists without a config: no note';
  IdC11a = 'C11 control: the project setting lint.config applies to the original index';
  IdC11b = 'C11 the project setting lint.config follows the copy';
  IdC12a = 'C12 control: the package index applies the config';
  IdC12b = 'C12 a copy of a package index applies the config';
  NotePat = 'no drag-lint-lint\.json was found';
  Src = 'interface'#10'function Scale(AValue: Integer): Integer;'#10'implementation'#10'function Scale(AValue: Integer): Integer;'#10'begin'#10'  Result := AValue * 8675309;'#10'end;'#10'end.'#10;

type
  /// <summary>One engine call: exit code and the two streams apart.</summary>
  TRun = record
    Exit: Integer;
    Out: string;
    Err: string;
  end;

var
  GEng: string;
  GWork: string;
  GFx: TC4Fx;

function Dl(const pArgs: array of string): TRun;
begin
  var R: TDLProcResult:= TDLProcess.Run(GEng, pArgs, GWork + '\cwd');
  Result.Exit:= R.ExitCode;
  Result.Out:= R.StdOut;
  Result.Err:= R.StdErr;
end;

function Rx(const pText, pPat: string): Boolean;
begin
  Result:= TRegEx.IsMatch(pText, pPat, [roIgnoreCase]);
end;

{ The magic-literal finding lines of an output, sorted ordinally as Sort-Object does. }
function Magic(const pText: string): TArray<string>;
begin
  var L: TList<string>:= TList<string>.Create;
  try
    for var Ln: string in pText.Replace(#13#10, #10).Split([#10]) do
      if Rx(Ln, ':\d+:\d+\s+\[\w+\]\s+magic-literal') then L.Add(Ln);
    L.Sort;
    Result:= L.ToArray;
  finally
    L.Free;
  end;
end;

function Joined(const pList: TArray<string>): string;
begin
  Result:= string.Join(#10, pList);
end;

procedure NewProject(const pRoot, pExt: string);
begin
  if pExt = 'dpr' then GFx.Put(pRoot + '\app\App.dpr', 'program App;'#10'uses'#10'  M in ''M.pas'';'#10'begin'#10'end.'#10)
  else GFx.Put(pRoot + '\app\App.dpk', 'package App;'#10'requires'#10'  rtl;'#10'contains'#10'  M in ''M.pas'';'#10'end.'#10);
  GFx.Put(pRoot + '\app\M.pas', 'unit M;'#10 + Src);
  Dl(['index', '--project', GFx.P(pRoot + '\app\App.' + pExt), '--db', TT4fDb.Guard(GFx.P(pRoot + '\app\_D-RAG\App.sqlite'))]);
end;

function NewCopy(const pRoot, pName: string): string;
begin
  TDirectory.CreateDirectory(GFx.P('copies\' + pName));
  Result:= TT4fDb.Guard(GFx.P('copies\' + pName + '\p.sqlite'));
  TFile.Copy(GFx.P(pRoot + '\app\_D-RAG\App.sqlite'), Result, True);
end;

function JsonHasItems(const pText: string): Boolean;
begin
  Result:= False;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(pText);
  try
    if V = nil then Exit;
    Result:= (V is not TJSONArray) or (TJSONArray(V).Count > 0);
  finally
    V.Free;
  end;
end;

procedure TDLT4fS10V153BugsConfigIndexedProjectTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  GFx:= TC4Fx.Create('t4fS10-bugscfg');
  try
    GEng:= TT3.Exe;
    GWork:= GFx.Work;
    TDirectory.CreateDirectory(GFx.P('cwd'));
    TDirectory.CreateDirectory(GFx.P('copies'));
    NewProject('repo', 'dpr');
    GFx.Put('repo\drag-lint-lint.json', '{ "enabled": ["magic-literal"] }');
    GFx.Put('other.json', '{ "disabled": ["magic-literal"] }');
    var Db: string:= NewCopy('repo', 'c1');

    var C1: TRun:= Dl(['lint-all', '--db', GFx.P('repo\app\_D-RAG\App.sqlite')]);
    var M1: TArray<string>:= Magic(C1.Out);
    FRec.Add(IdC1, Length(M1) > 0, 'exit=' + IntToStr(C1.Exit) + ' out=' + C1.Out);
    var C2: TRun:= Dl(['lint-all', '--db', Db]);
    FRec.Add(IdC2, (Length(M1) > 0) and (Joined(Magic(C2.Out)) = Joined(M1)), 'exit=' + IntToStr(C2.Exit) + ' got=' + IntToStr(Length(Magic(C2.Out))) + ' want=' + IntToStr(Length(M1)));
    var C3: TRun:= Dl(['lint-all', '--db', Db, '--project', GFx.P('repo\app\App.dpr')]);
    FRec.Add(IdC3, Length(Magic(C3.Out)) > 0, 'exit=' + IntToStr(C3.Exit));
    var C4: TRun:= Dl(['lint-all', '--db', Db, '--config', GFx.P('other.json')]);
    FRec.Add(IdC4, Rx(C4.Out, 'scanned') and (Length(Magic(C4.Out)) = 0), 'exit=' + IntToStr(C4.Exit) + ' ' + C4.Out);
    var Db5: string:= NewCopy('repo', 'c5');
    TFile.Copy(GFx.P('other.json'), GFx.P('copies\c5\drag-lint-lint.json'), True);
    var C5: TRun:= Dl(['lint-all', '--db', Db5]);
    FRec.Add(IdC5, Rx(C5.Out, 'scanned') and (Length(Magic(C5.Out)) = 0), 'exit=' + IntToStr(C5.Exit));
    var C6: TRun:= Dl(['lint-all', '--db', Db, '--json']);
    FRec.Add(IdC6, JsonHasItems(C6.Out) and C6.Out.Contains('"magic-literal"') and not Rx(C6.Err, NotePat), 'err=[' + C6.Err + '] out=' + Copy(C6.Out, 1, 300));  // dl:ok large-magic-number@9604, magic-literal@9604 -- REVIEWED 2026-12-09 DTEST4F: expected literal copied from the runner check (counts, indexes, timeouts)

    NewProject('gone', 'dpr');
    var Db7: string:= NewCopy('gone', 'c7');
    TDirectory.Delete(GFx.P('gone'), True);
    var C7: TRun:= Dl(['lint-all', '--db', Db7]);
    FRec.Add(IdC7, (TRegEx.Matches(C7.Err, NotePat, [roIgnoreCase]).Count = 1) and Rx(C7.Err, '--config') and C7.Err.Contains(GFx.P('copies\c7')), 'err=[' + C7.Err + ']');
    var C8: TRun:= Dl(['lint-all', '--db', Db7, '--json']);
    FRec.Add(IdC8, not Rx(C8.Err + C8.Out, NotePat), 'err=[' + C8.Err + ']');
    GFx.Put('folder\N.pas', 'unit N;'#10'interface'#10'implementation'#10'end.'#10);
    Dl(['index', GFx.P('folder'), '--db', TT4fDb.Guard(GFx.P('copies\folder.sqlite'))]);
    var C9: TRun:= Dl(['lint-all', '--db', GFx.P('copies\folder.sqlite')]);
    FRec.Add(IdC9, Rx(C9.Out, 'scanned') and not Rx(C9.Err + C9.Out, NotePat), 'out=[' + C9.Out + '] err=[' + C9.Err + ']');
    NewProject('bare', 'dpr');
    var Db10: string:= NewCopy('bare', 'c10');
    var C10: TRun:= Dl(['lint-all', '--db', Db10]);
    FRec.Add(IdC10, Rx(C10.Out, 'scanned') and not Rx(C10.Err + C10.Out, NotePat), 'err=[' + C10.Err + ']');

    NewProject('setproj', 'dpr');
    GFx.Put('setproj\app\rules.json', '{ "enabled": ["magic-literal"] }');
    GFx.Put('setproj\app\_D-RAG\drag-lint-project.json', '{ "lint": { "config": "rules.json" } }');
    var S0: TRun:= Dl(['lint-all', '--db', GFx.P('setproj\app\_D-RAG\App.sqlite')]);
    var Db11: string:= NewCopy('setproj', 'c11');
    var C11: TRun:= Dl(['lint-all', '--db', Db11]);
    FRec.Add(IdC11a, Length(Magic(S0.Out)) > 0, 'err=' + S0.Err);
    FRec.Add(IdC11b, Length(Magic(C11.Out)) > 0, 'err=' + C11.Err);

    NewProject('pkg', 'dpk');
    GFx.Put('pkg\drag-lint-lint.json', '{ "enabled": ["magic-literal"] }');
    var P0: TRun:= Dl(['lint-all', '--db', GFx.P('pkg\app\_D-RAG\App.sqlite')]);
    var Db12: string:= NewCopy('pkg', 'c12');
    var C12: TRun:= Dl(['lint-all', '--db', Db12]);
    FRec.Add(IdC12a, Length(Magic(P0.Out)) > 0, 'out=' + P0.Out);
    FRec.Add(IdC12b, Length(Magic(C12.Out)) > 0, 'out=' + C12.Out + ' err=' + C12.Err);
  finally
    FreeAndNil(GFx);
  end;
end;

procedure TDLT4fS10V153BugsConfigIndexedProjectTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fS10V153BugsConfigIndexedProjectTest.T1S10BugsConfigCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1S10BugsConfigCheck', [IdC1, IdC2, IdC3, IdC4, IdC5, IdC6, IdC7, IdC8, IdC9, IdC10, IdC11a, IdC11b, IdC12a, IdC12b]);
  TDUnitX.RegisterTestFixture(TDLT4fS10V153BugsConfigIndexedProjectTest);

end.
