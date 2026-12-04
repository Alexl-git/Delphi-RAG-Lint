unit DLT.T2o1.Lintscope;

/// <summary>Twin of run_v161_LINTSCOPE.ps1 (1.61 lane LINTSCOPE): `lint file` and `lint-all` on the same index agree, and a COPY of a project index lints like the original. T1 a copy keeps the project's ownRoots / excludeRoots; T2 a sibling-folder unit takes the indexed project's drag-lint-lint.json; T3 review-marker-unused is reported by both verbs; T4 `lint file --enable is-never-true` reports what --rule and lint-all --enable report, and judges a marker for it.</summary>
/// <remarks>Same checks and expectations as the runner (T1 x3, T2 x5, T3 x2, T4 x6). The engine runs in-process (TDLEngine) from a scratch cwd, stdout and stderr apart as the runner's Start-Process redirects; the runner's hermetic engine copy is the tester's own engine home. Category t2o1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v161_LINTSCOPE.ps1 twin.</summary>
  [TestFixture]
  [Category('t2o1')]
  TDLT2o1LintscopeTest = class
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
    procedure O1LintscopeCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  System.Generics.Collections,
  DLT.Engine,
  DLT.TwinKit;

const
  Swallow = 'interface'#10'procedure P;'#10'implementation'#10'procedure P;'#10'begin'#10'  try'#10'  except'#10'  end;'#10'end;'#10'end.'#10;

/// <summary>Runs one verb from the scratch cwd.</summary>
function Dl(pFx: TC4Fx; const pArgs: array of string): TDLRunResult;
begin
  Result:= TDLEngine.Run(pArgs, pFx.P('cwd'));
end;

/// <summary>"file:line" of every finding of one rule in a text report, sorted.</summary>
function Hits(const pText, pRule: string): TArray<string>;
begin
  Result:= nil;
  var Head: TRegEx:= TRegEx.Create(':\d+:\d+\s+\[\w+\]\s+' + TRegEx.Escape(pRule) + ':');
  var Loc: TRegEx:= TRegEx.Create('([^\\/]+\.(pas|dpr)):(\d+):');
  for var L: string in pText.Replace(#13#10, #10).Split([#10]) do
    if Head.IsMatch(L) then
    begin
      var M: TMatch:= Loc.Match(L);
      if M.Success then
        Result:= Result + [M.Groups[1].Value + ':' + M.Groups[3].Value];
    end;
  TArray.Sort<string>(Result);
end;

/// <summary>The sorted distinct unit names (M, V, L) a lint-all report names.</summary>
function UnitsNamed(const pText: string): string;
begin
  var Seen: TList<string>:= TList<string>.Create;
  try
    var Rx: TRegEx:= TRegEx.Create('\\(M|V|L)\.pas:\d+:');
    for var L: string in pText.Replace(#13#10, #10).Split([#10]) do
    begin
      var M: TMatch:= Rx.Match(L);
      if M.Success and not Seen.Contains(M.Groups[1].Value) then
        Seen.Add(M.Groups[1].Value);
    end;
    Seen.Sort;
    Result:= string.Join(',', Seen.ToArray);
  finally
    Seen.Free;
  end;
end;

/// <summary>The sorted hits joined by a comma.</summary>
function J(const pHits: TArray<string>): string;
begin
  Result:= string.Join(',', pHits);
end;

/// <summary>Copies a DB into copies\name and returns the copy's path.</summary>
function CopyDb(pFx: TC4Fx; const pFrom, pName: string): string;
begin
  TDirectory.CreateDirectory(pFx.P('copies\' + pName));
  Result:= pFx.P('copies\' + pName + '\' + ExtractFileName(pFrom));
  TFile.Copy(pFrom, Result);
end;

procedure TDLT2o1LintscopeTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2olintscope');
  try
    TDirectory.CreateDirectory(Fx.P('cwd'));
    // ---- T1: ownRoots / excludeRoots on a copy
    Fx.Put('t1\app\App.dpr', 'program App;'#10'uses'#10'  M in ''M.pas'','#10'  V in ''vendor\V.pas'','#10'  L in ''..\lib\L.pas'';'#10'begin'#10'end.'#10);
    Fx.Put('t1\app\M.pas', 'unit M;'#10 + Swallow);
    Fx.Put('t1\app\vendor\V.pas', 'unit V;'#10 + Swallow);
    Fx.Put('t1\lib\L.pas', 'unit L;'#10 + Swallow);
    Fx.Put('t1\app\_D-RAG\drag-lint-project.json', '{ "ownRoots": ["."], "excludeRoots": ["vendor"] }');
    Dl(Fx, ['index', '--project', Fx.P('t1\app\App.dpr'), '--db', Fx.P('t1\app\_D-RAG\App.sqlite')]);
    var Orig: TDLRunResult:= Dl(Fx, ['lint-all', '--db', Fx.P('t1\app\_D-RAG\App.sqlite')]);
    var Files0: string:= UnitsNamed(Orig.StdOut);
    FRec.Add('T1 control: the original index reports M only (V excluded, L outside the root)', Files0 = 'M', 'got [' + Files0 + '] out=' + Orig.StdOut);
    var Db1: string:= CopyDb(Fx, Fx.P('t1\app\_D-RAG\App.sqlite'), 't1');
    var Cp: TDLRunResult:= Dl(Fx, ['lint-all', '--db', Db1]);
    FRec.Add('T1 a copy of the index keeps ownRoots / excludeRoots (reports M only)', UnitsNamed(Cp.StdOut) = 'M', 'got [' + UnitsNamed(Cp.StdOut) + ']');
    FRec.Add('T1 a copy of an index whose project is here: no "no ownership scoping" note', not (Cp.StdOut + Cp.StdErr).Contains('no ownership scoping'), 'err=' + Cp.StdErr);

    // ---- T2: a sibling-folder unit takes the indexed project's config
    Fx.Put('t2\client\App.dpr', 'program App;'#10'uses'#10'  C in ''..\common\C.pas'';'#10'begin'#10'end.'#10);
    Fx.Put('t2\common\C.pas', 'unit C;'#10'interface'#10'function Twice(Count: Integer): Integer;'#10'implementation'#10'function Twice(Count: Integer): Integer;'#10'begin'#10'  Result := Count + Count;'#10'end;'#10'end.'#10);
    Fx.Put('t2\client\drag-lint-lint.json', '{ "naming": { "param_prefix": "" } }');
    var Db2: string:= Fx.P('t2\client\_D-RAG\App.sqlite');
    Dl(Fx, ['index', '--project', Fx.P('t2\client\App.dpr'), '--db', Db2]);
    var Bare: TDLRunResult:= Dl(Fx, ['lint', Fx.P('t2\common\C.pas'), '--rule', 'param-name-prefix']);
    FRec.Add('T2 control: without an index the defaults apply (the rule is live)', Length(Hits(Bare.StdOut, 'param-name-prefix')) > 0, 'out=' + Bare.StdOut);
    var All2: TDLRunResult:= Dl(Fx, ['lint-all', '--db', Db2, '--rule', 'param-name-prefix']);
    FRec.Add('T2 control: lint-all on the index applies the project config (0)', All2.StdOut.Contains('scanned') and (Length(Hits(All2.StdOut, 'param-name-prefix')) = 0), 'out=' + All2.StdOut);
    var One2: TDLRunResult:= Dl(Fx, ['lint', Fx.P('t2\common\C.pas'), '--db', Db2, '--rule', 'param-name-prefix']);
    FRec.Add('T2 lint <sibling unit> --db agrees with lint-all (0)', Length(Hits(One2.StdOut, 'param-name-prefix')) = 0, 'out=' + One2.StdOut);
    var DbC2: string:= CopyDb(Fx, Db2, 't2');
    var Cp2: TDLRunResult:= Dl(Fx, ['lint', Fx.P('t2\common\C.pas'), '--db', DbC2, '--rule', 'param-name-prefix']);
    FRec.Add('T2 the same on a copy of the index (0)', Length(Hits(Cp2.StdOut, 'param-name-prefix')) = 0, 'out=' + Cp2.StdOut);
    Fx.Put('t2\common\drag-lint-lint.json', '{ }');
    var Near: TDLRunResult:= Dl(Fx, ['lint', Fx.P('t2\common\C.pas'), '--db', Db2, '--rule', 'param-name-prefix']);
    FRec.Add('T2 control: a config at or above the file still wins (defaults -> fires)', Length(Hits(Near.StdOut, 'param-name-prefix')) > 0, 'out=' + Near.StdOut);
    TFile.Delete(Fx.P('t2\common\drag-lint-lint.json'));

    // ---- T3: review-marker-unused parity
    Fx.Put('t3\app\App.dpr', 'program App;'#10'uses'#10'  K in ''K.pas'';'#10'begin'#10'end.'#10);
    Fx.Put('t3\app\K.pas', 'unit K;'#10'interface'#10'procedure Q;'#10'implementation'#10'// the parser leaves a TODO comment here  // dl:ok compiler-magic-comments -- prose'#10'procedure Q;'#10'begin'#10'end;'#10'end.'#10);
    var Db3: string:= Fx.P('t3\app\_D-RAG\App.sqlite');
    Dl(Fx, ['index', '--project', Fx.P('t3\app\App.dpr'), '--db', Db3]);
    var A3: TDLRunResult:= Dl(Fx, ['lint-all', '--db', Db3]);
    var F3: TDLRunResult:= Dl(Fx, ['lint', Fx.P('t3\app\K.pas'), '--db', Db3]);
    var Ha: TArray<string>:= Hits(A3.StdOut, 'review-marker-unused');
    var Hf: TArray<string>:= Hits(F3.StdOut, 'review-marker-unused');
    FRec.Add('T3 lint-all reports the marker that suppresses nothing', TTwinKit.Has(Ha, 'K.pas:5'), 'got [' + J(Ha) + ']');
    FRec.Add('T3 lint <file> reports the same review-marker-unused set', J(Ha) = J(Hf), 'all [' + J(Ha) + '] file [' + J(Hf) + ']');

    // ---- T4: --enable of an OFF opt-in-gated project rule on lint <file>
    Fx.CopyFixture('tests\lint-project\ref-type-rules', 't4');
    var Db4: string:= Fx.P('t4.sqlite');
    var Use: string:= Fx.P('t4\uRtUse.pas');
    Dl(Fx, ['index', Fx.P('t4'), '--db', Db4]);
    var Rule: TArray<string>:= Hits(Dl(Fx, ['lint', Use, '--db', Db4, '--rule', 'is-never-true']).StdOut, 'is-never-true');
    var Enab: TArray<string>:= Hits(Dl(Fx, ['lint', Use, '--db', Db4, '--enable', 'is-never-true']).StdOut, 'is-never-true');
    var Alle: TArray<string>:= Hits(Dl(Fx, ['lint-all', '--db', Db4, '--enable', 'is-never-true']).StdOut, 'is-never-true');
    var Offr: TArray<string>:= Hits(Dl(Fx, ['lint', Use, '--db', Db4]).StdOut, 'is-never-true');
    FRec.Add('T4 control: --rule reports is-never-true', Length(Rule) > 0, '');
    FRec.Add('T4 control: a plain lint <file> keeps is-never-true OFF (Q161-6 B)', Length(Offr) = 0, 'got [' + J(Offr) + ']');
    FRec.Add('T4 lint <file> --enable reports what --rule reports', J(Enab) = J(Rule), 'enable [' + J(Enab) + '] rule [' + J(Rule) + ']');
    FRec.Add('T4 lint <file> --enable agrees with lint-all --enable', J(Enab) = J(Alle), 'enable [' + J(Enab) + '] all [' + J(Alle) + ']');
    // A marker for the enabled rule on a CONTROL line suppresses nothing: judged, so reported unused.
    var Lines: TArray<string>:= TFile.ReadAllLines(Use, TEncoding.ASCII);
    var Ctl: Integer:= 0;
    for var I: Integer:= 0 to High(Lines) do
      if Lines[I].Contains('// CONTROL-NEVER-DOWN') then
      begin
        Ctl:= I;
        Break;
      end;
    Lines[Ctl]:= Lines[Ctl].Replace('// CONTROL-NEVER-DOWN', '// dl:ok is-never-true -- control line');
    TFile.WriteAllLines(Use, Lines, TEncoding.ASCII);
    Dl(Fx, ['index', Fx.P('t4'), '--db', Db4]);
    var Want: string:= 'uRtUse.pas:' + IntToStr(Ctl + 1);
    var Mk: TArray<string>:= Hits(Dl(Fx, ['lint', Use, '--db', Db4, '--enable', 'is-never-true']).StdOut, 'review-marker-unused');
    FRec.Add('T4 --enable: a dl:ok is-never-true that suppresses nothing is judged unused', TTwinKit.Has(Mk, Want), 'got [' + J(Mk) + '] want ' + Want);
    var Mk0: TArray<string>:= Hits(Dl(Fx, ['lint', Use, '--db', Db4]).StdOut, 'review-marker-unused');
    FRec.Add('T4 control: without --enable the OFF rule is not evaluated, so its marker is not judged', not TTwinKit.Has(Mk0, Want), 'got [' + J(Mk0) + ']');
  finally
    Fx.Free;
  end;
end;

procedure TDLT2o1LintscopeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2o1LintscopeTest.O1LintscopeCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('O1LintscopeCheck', ['T1 control: the original index reports M only (V excluded, L outside the root)', 'T1 a copy of the index keeps ownRoots / excludeRoots (reports M only)',
    'T1 a copy of an index whose project is here: no "no ownership scoping" note', 'T2 control: without an index the defaults apply (the rule is live)',
    'T2 control: lint-all on the index applies the project config (0)', 'T2 lint <sibling unit> --db agrees with lint-all (0)', 'T2 the same on a copy of the index (0)',
    'T2 control: a config at or above the file still wins (defaults -> fires)', 'T3 lint-all reports the marker that suppresses nothing', 'T3 lint <file> reports the same review-marker-unused set',
    'T4 control: --rule reports is-never-true', 'T4 control: a plain lint <file> keeps is-never-true OFF (Q161-6 B)', 'T4 lint <file> --enable reports what --rule reports',
    'T4 lint <file> --enable agrees with lint-all --enable', 'T4 --enable: a dl:ok is-never-true that suppresses nothing is judged unused',
    'T4 control: without --enable the OFF rule is not evaluated, so its marker is not judged']);
  TDUnitX.RegisterTestFixture(TDLT2o1LintscopeTest);

end.
