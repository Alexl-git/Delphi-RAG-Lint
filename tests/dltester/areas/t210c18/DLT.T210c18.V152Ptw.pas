unit DLT.T210c18.V152Ptw;

/// <summary>Twin of run_v152_PTW.ps1: parameter-type-too-wide, OFF by default since 2.8, with an autofix. Fixture tests\lint\parameter-type-too-wide.project copied to a scratch folder and indexed into app\_D-RAG\PtwDemo.sqlite (a project anchor; library code lib\ lies outside its roots). A1 lint-all --rule: exactly the FIRE lines, one check per SILENT twin; A2 the same through lint-project; A3 an unanchored copy of the index reports PtwLib (positive control); A4 / A5 the rule is ON by default; A6 / A7 the rules --json row and the severity; B1..B6 the fix (line fix with --compile-gate, only that finding, an independent msbuild, reindex, a fix on a SILENT line writes nothing, fix-all).</summary>
/// <remarks>ENGDCC: the engine compiles (--rsvars) through TT4eDcc.GatedRun; the independent msbuild runs through TT4e9.GatedBat. Every case is a scratch copy. Without rsvars.bat the B checks pass with a SKIP detail where the runner printed [SKIP]. 43 checks -> 43 tests. Category t210c18.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v152_PTW.ps1 twin.</summary>
  [TestFixture]
  [Category('t210c18')]
  TDLT210c18V152PtwTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole runner script once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1V152PtwCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Types,
  System.Math,
  System.Classes,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Process,
  DLT.Paths,
  DLT.T4e.Dcc,
  DLT.T4e9.Common;

const
  RULE = 'parameter-type-too-wide';
  MIN_FIRE = 3;
  MIN_SILENT = 8;
  FX_PTW = 'tests\lint\parameter-type-too-wide.project';
  NAMES: array[0..42] of string = (
    'C0 control: the fixture holds FIRE and SILENT twins',
    'C1 control: the index exists',
    'A1 lint-all --rule: exactly the FIRE lines',
    'A1 lint-all silent: published-routine twin PtwForm.pas:14',
    'A1 lint-all silent: dfm-bound twin PtwForm.pas:16',
    'A1 lint-all silent: routine-as-value twin PtwUse.pas:27',
    'A1 lint-all silent: virtual-routine twin PtwUse.pas:33',
    'A1 lint-all silent: virtual-routine twin PtwUse.pas:38',
    'A1 lint-all silent: implements-interface twin PtwUse.pas:43',
    'A1 lint-all silent: routine-as-value twin PtwUse.pas:47',
    'A1 lint-all silent: outside-roots twin PtwLib.pas:12',
    'A2 lint-project --rule: exactly the FIRE lines',
    'A2 lint-project silent: published-routine twin PtwForm.pas:14',
    'A2 lint-project silent: dfm-bound twin PtwForm.pas:16',
    'A2 lint-project silent: routine-as-value twin PtwUse.pas:27',
    'A2 lint-project silent: virtual-routine twin PtwUse.pas:33',
    'A2 lint-project silent: virtual-routine twin PtwUse.pas:38',
    'A2 lint-project silent: implements-interface twin PtwUse.pas:43',
    'A2 lint-project silent: routine-as-value twin PtwUse.pas:47',
    'A2 lint-project silent: outside-roots twin PtwLib.pas:12',
    'A3 control: an ad-hoc (unanchored) index reports PtwLib',
    'A4 plain lint-all: OFF by default, --enable finds all',
    'A5 plain lint-project: OFF by default, --enable finds all',
    'A6 rules --json has the row',
    'A6 default OFF',
    'A6 severity warning',
    'A6 fixable',
    'A7 findings are warnings',
    'B1 the declaration says TMid',
    'B1 the implementation header says TMid',
    'B1 PtwBase joins the uses clause',
    'B1 the gate did not refuse',
    'B2 only that finding: FreeMid keeps TLeaf',
    'B2 the file changed at all',
    'B3 independent msbuild of the fixed project',
    'B4 ViaMid no longer fires',
    'B4 control: FreeMid and PubFree still fire',
    'B4 every SILENT twin stays silent',
    'B5 a fix on a SILENT line (virtual) writes nothing',
    'B6 fix-all: FreeMid narrowed too',
    'B6 fix-all: the virtual twin untouched',
    'B6 fix-all: PtwBase named once in the interface uses',
    'B6 the project still builds');

type
  /// <summary>One FIRE / SILENT marker line of the fixture: file:line and its tag.</summary>
  TPtwMark = record
    Key, Tag: string;
  end;

function Ids: TArray<string>;
begin
  Result:= [];
  for var N: string in NAMES do
    Result:= Result + [N];
end;

function Markers(const pRoot, pPattern: string): TArray<TPtwMark>;
begin
  Result:= [];
  var Files: TArray<string>:= TDirectory.GetFiles(pRoot, '*.pas', TSearchOption.soAllDirectories);
  TArray.Sort<string>(Files);
  var Rx: TRegEx:= TRegEx.Create(pPattern);
  for var F: string in Files do
  begin
    var Ls: TArray<string>:= TFile.ReadAllLines(F);
    for var I: Integer:= 0 to High(Ls) do
    begin
      var M: TMatch:= Rx.Match(Ls[I]);
      if M.Success then
      begin
        var K: TPtwMark;
        K.Key:= TPath.GetFileName(F) + ':' + (I + 1).ToString;
        K.Tag:= M.Groups[1].Value;
        Result:= Result + [K];
      end;
    end;
  end;
end;

function Join(const pItems: TArray<string>): string;
begin
  Result:= string.Join(',', pItems);
end;

function SortedKeys(const pMarks: TArray<TPtwMark>; const pSkip: string = ''): TArray<string>;
begin
  Result:= [];
  for var M: TPtwMark in pMarks do
    if M.Key <> pSkip then
      Result:= Result + [M.Key];
  TArray.Sort<string>(Result);
end;

function Contains(const pItems: TArray<string>; const pKey: string): Boolean;
begin
  Result:= False;
  for var S: string in pItems do
    if S = pKey then
      Exit(True);
end;

/// <summary>The runner's RuleHits: findings of the rule as file:line, sorted (engine stdout only).</summary>
function RuleHits(pFx: TT4e9Fx; const pVerb, pDb: string; const pExtra: array of string): TArray<string>;  // dl:ok parameter-type-too-wide@5a21 -- REVIEWED 2026-12-20 CONV18: the parameter is the area scratch fixture type; the shared TC4Fx base is only what this helper happens to use
begin
  Result:= [];
  var A: TArray<string>:= [pVerb, '--db', pDb, '--library-db', 'none', '--format', 'json'];
  for var X: string in pExtra do
    A:= A + [X];
  pFx.OutOnly:= True;
  var R: TC4Res:= pFx.Run(A);
  if R.J is TJSONArray then
    for var V: TJSONValue in TJSONArray(R.J) do
      if (V is TJSONObject) and (C4Str(V, 'rule') = RULE) then
        Result:= Result + [TPath.GetFileName(C4Str(V, 'file_path')) + ':' + C4Int(V, 'start_line').ToString];
  TArray.Sort<string>(Result);
end;

function Severities(pFx: TT4e9Fx; const pDb: string): string;  // dl:ok parameter-type-too-wide@6b32 -- REVIEWED 2026-12-20 CONV18: the parameter is the area scratch fixture type; the shared TC4Fx base is only what this helper happens to use
begin
  Result:= '';
  pFx.OutOnly:= True;
  var R: TC4Res:= pFx.Run(['lint-all', '--db', pDb, '--library-db', 'none', '--format', 'json', '--rule', RULE]);
  var Seen: TStringList:= TStringList.Create;
  try
    Seen.Sorted:= True;
    Seen.Duplicates:= dupIgnore;
    if R.J is TJSONArray then
      for var V: TJSONValue in TJSONArray(R.J) do
        if (V is TJSONObject) and (C4Str(V, 'rule') = RULE) then
          Seen.Add(C4Str(V, 'severity'));
    Result:= Seen.CommaText;
  finally
    Seen.Free;
  end;
end;

procedure TDLT210c18V152PtwTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TT4e9Fx:= TT4e9Fx.Create('t210c18ptw');
  try
    try
      var Nm: TArray<string>:= Ids;
      var Idx: Integer:= 0;
      var Ck: TProc<Boolean, string>:= procedure(pOk: Boolean; pDetail: string)
        begin
          FRec.Add(Nm[Idx], pOk, pDetail.Substring(0, Min(600, Length(pDetail))));  // dl:ok magic-literal@5094, large-magic-number@5094 -- REVIEWED 2026-12-20 CONV18: test expectation value (count, size, limit or code page) of the checked runner scenario
          Inc(Idx);
        end;
      Fx.CopyFixture(FX_PTW, 'fx');
      var Root: string:= Fx.P('fx');
      var App: string:= TPath.Combine(Root, 'app');
      var Proj: string:= TPath.Combine(App, 'PtwDemo.dproj');
      var Use: string:= TPath.Combine(App, 'PtwUse.pas');
      var Db: string:= TPath.Combine(App, '_D-RAG\PtwDemo.sqlite');
      var HaveDcc: Boolean:= TT4eDcc.Available;
      var Reindex: TProc:= procedure
        begin
          Fx.IndexProj(Proj, Db, ['--library-db', 'none']);
        end;
      var Fix: TFunc<TArray<string>, string>:= function(pExtra: TArray<string>): string
        begin
          var A: TArray<string>:= ['lint', Use, '--db', Db, '--library-db', 'none', '--rule', RULE, '--fix', '--fix-rule', RULE, '--apply',
            '--project', Proj, '--no-backup', '--rsvars', T4E_RSVARS];
          for var X: string in pExtra do
            A:= A + [X];
          Result:= TT4eDcc.GatedRun(TDLPaths.EngineExe, A, Fx.Work).Both;
        end;
      var Build: TFunc<string, Boolean>:= function(pTag: string): Boolean
        begin
          var R: TDLProcResult:= TT4e9.GatedBat(App, 'build_' + pTag + '.bat', ['cd /D "' + App + '"',
            'msbuild /t:Build /p:Config=Debug /p:Platform=Win64 /v:minimal PtwDemo.dproj']);
          Result:= R.StdOut.Contains('BUILD_EXITCODE=0');
        end;
      Reindex();
      var Fire: TArray<TPtwMark>:= Markers(Root, '//\s*FIRE (\w+)\s*$');
      var Silent: TArray<TPtwMark>:= Markers(Root, '//\s*SILENT ([a-z-]+)\s*$');
      var Want: string:= Join(SortedKeys(Fire));
      Ck((Length(Fire) >= MIN_FIRE) and (Length(Silent) >= MIN_SILENT), Format('fire=%d silent=%d', [Length(Fire), Length(Silent)]));
      Ck(TFile.Exists(Db), Db);
      // A1 / A2: the rule asked by name
      for var Verb: string in ['lint-all', 'lint-project'] do
      begin
        var Got: TArray<string>:= RuleHits(Fx, Verb, Db, ['--rule', RULE]);
        Ck(Join(Got) = Want, 'got [' + Join(Got) + '] want [' + Want + ']');
        for var S: TPtwMark in Silent do
          Ck(not Contains(Got, S.Key), S.Key);
      end;
      // A3: positive control -- an unanchored copy is linted unscoped, so library code fires
      var Adhoc: string:= Fx.P('adhoc.sqlite');
      TFile.Copy(Db, Adhoc);
      var Un: TArray<string>:= RuleHits(Fx, 'lint-all', Adhoc, ['--rule', RULE]);
      Ck(Contains(Un, 'PtwLib.pas:12'), 'got [' + Join(Un) + ']');
      // A4 / A5: OFF by default since 2.8; --enable gives the full list
      for var Verb: string in ['lint-all', 'lint-project'] do
      begin
        TDLProcess.PlainDefaults:= True;  { the subject is a run without --enable }
        try
          var Plain: TArray<string>:= RuleHits(Fx, Verb, Db, []);
          var Named: TArray<string>:= RuleHits(Fx, Verb, Db, ['--enable', RULE]);
          Ck((Plain = nil) and (Join(Named) = Want), 'plain [' + Join(Plain) + '] enabled [' + Join(Named) + ']');
        finally
          TDLProcess.PlainDefaults:= False;
        end;
      end;
      // A6: catalog row
      Fx.OutOnly:= True;
      var Rj: TC4Res:= Fx.Run(['rules', '--json']);
      var Row: TJSONObject:= nil;
      var Rows: TJSONArray:= nil;
      if Rj.J is TJSONArray then
        Rows:= TJSONArray(Rj.J)
      else if Rj.J is TJSONObject then
        Rows:= TJSONObject(Rj.J).GetValue('rules') as TJSONArray;
      if Rows <> nil then
        for var V: TJSONValue in Rows do
          if (V is TJSONObject) and (C4Str(V, 'id') = RULE) then
          begin
            Row:= TJSONObject(V);
            Break;
          end;
      Ck(Row <> nil, '');
      Ck((Row <> nil) and not C4IsTrue(Row, 'default_enabled') and not C4IsTrue(Row, 'enabled'), '');
      Ck((Row <> nil) and (C4Str(Row, 'default_severity') = 'warning'), '');
      Ck((Row <> nil) and C4IsTrue(Row, 'fixable'), '');
      var Sev: string:= Severities(Fx, Db);
      Ck(Sev = 'warning', '[' + Sev + ']');
      // B: the fix
      if HaveDcc then
      begin
        var ViaMid: string:= '';
        for var M: TPtwMark in Fire do
          if M.Key.StartsWith('PtwUse.pas:') then
          begin
            ViaMid:= M.Key.Substring(M.Key.IndexOf(':') + 1);
            Break;
          end;
        var Before: string:= TFile.ReadAllText(Use);
        var Out1: string:= Fix(['--fix-line', ViaMid, '--compile-gate']);
        var After: string:= TFile.ReadAllText(Use);
        Ck(C4Rx(After, 'procedure ViaMid\(pP: TMid\); // FIRE TMid'), Out1);
        Ck(C4Rx(After, 'procedure THost\.ViaMid\(pP: TMid\);'), Out1);
        Ck(TRegEx.IsMatch(After, 'interface.*?uses[^;]*\bPtwBase\b[^;]*;.*?type', [roSingleLine]), Out1);
        Ck(not C4Rx(Out1, 'REFUSED|rolled back'), Out1);
        Ck(C4Rx(After, 'procedure FreeMid\(pP: TLeaf\); // FIRE TMid'), Out1);
        Ck(After <> Before, '');
        Ck(Build('b3'), '');
        Reindex();
        // the uses edit shifted lines: re-read the markers from the edited copy
        Fire:= Markers(Root, '//\s*FIRE (\w+)\s*$');
        Silent:= Markers(Root, '//\s*SILENT ([a-z-]+)\s*$');
        var ViaNow: string:= Markers(Root, '(procedure ViaMid)\(')[0].Key;
        var Got: TArray<string>:= RuleHits(Fx, 'lint-all', Db, ['--rule', RULE]);
        Ck(not Contains(Got, ViaNow), 'ViaMid at ' + ViaNow + '; got [' + Join(Got) + ']');
        Ck(Join(SortedKeys(Fire, ViaNow)) = Join(Got), 'got [' + Join(Got) + '] want [' + Join(SortedKeys(Fire, ViaNow)) + ']');
        var Loud: Integer:= 0;
        for var S: TPtwMark in Silent do
          if Contains(Got, S.Key) then
            Inc(Loud);
        Ck(Loud = 0, '');
        var Virt: string:= '';
        for var S: TPtwMark in Silent do
          if (S.Tag = 'virtual-routine') and S.Key.StartsWith('PtwUse.pas:') then
          begin
            Virt:= S.Key.Substring(S.Key.IndexOf(':') + 1);
            Break;
          end;
        var Snap: TBytes:= TFile.ReadAllBytes(Use);
        Fix(['--fix-line', Virt, '--compile-gate']);
        Ck(C4SameBytes(Snap, TFile.ReadAllBytes(Use)), '');
        var Out6: string:= Fix(['--compile-gate']);
        var T6: string:= TFile.ReadAllText(Use);
        Ck(C4Rx(T6, 'procedure FreeMid\(pP: TMid\);'), Out6);
        Ck(C4Rx(T6, 'procedure Handle\(pP: TLeaf\); virtual;'), Out6);
        Ck(TRegEx.Matches(T6, '\bPtwBase\b').Count = 1, TRegEx.Matches(T6, '\bPtwBase\b').Count.ToString);
        Ck(Build('b6'), '');
      end
      else
      begin
        for var I: Integer:= Idx to High(Nm) do
          Ck(True, 'SKIP: no rsvars.bat (' + T4E_RSVARS + ')');
      end;
    except
      on Ex: Exception do
        TT4e9.NotReached(FRec, Ids, FRec.Count, Ex.ClassName + ': ' + Ex.Message);
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT210c18V152PtwTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT210c18V152PtwTest.T1V152PtwCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1V152PtwCheck', Ids);
  TDUnitX.RegisterTestFixture(TDLT210c18V152PtwTest);

end.