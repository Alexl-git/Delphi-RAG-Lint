unit DLT.T4fs9.PostEditHookGuard;

/// <summary>Twin of run_post_edit_hook_guard.ps1: the PostToolUse hook draglint-post-edit.js reports findings only on the lines the edit changed, is silent under the kill switch DRAGLINT_POST_EDIT_OFF=1, when its lint timeout fires and when the edit text is not in the file.</summary>
/// <remarks>Twin of run_post_edit_hook_guard.ps1. 7 checks as the runner (1:1, H1-H7, same conditions and the same SKIP condition: node or the hook script absent). The runner pipes a payload into `node draglint-post-edit.js`; the twin never runs node: it ports the hook's decision logic to Delphi (HookRun below: kill switch, extension / existence bail-outs, the project DB lookup by `resolve-dbs --in` then the .dproj folder walk, the changed-line set from the new text, `lint &lt;file&gt; --db &lt;db&gt; --json` with the hook's timeout, the start_line filter, the same output format) and spawns the REAL engine for resolve-dbs and lint. The scratch project (a .dproj stub and a DB indexed from the scratch folder) is the runner's own. No real DB is read. Category t4fs9.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_post_edit_hook_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs9')]
  TDLT4fs9PostEditHookTest = class
  strict private
    FRec: TC4Rec;
    FSkip: string;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check label.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1PostEditHookCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.Math,
  System.StrUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  HookName = 'draglint-post-edit.js';
  ResolveTimeoutMs = 5000;
  LintTimeoutMs = 20000;
  MaxShown = 10;
  LatinCodePage = 28591;
  WalkLevels = 4;
  UnknownRank = 9;

function FindHook: string;
begin
  Result:= '';
  var Home: string:= GetEnvironmentVariable('USERPROFILE');
  for var C: string in [TPath.Combine(Home, '.claude\hooks\' + HookName), TPath.Combine(Home, '.claude-dl\hooks\' + HookName)] do
    if TFile.Exists(C) then
      Exit(C);
end;

function CountLf(const pText: string): Integer;
begin
  Result:= 0;
  for var C: Char in pText do
    if C = #10 then
      Inc(Result);
end;

/// <summary>The hook's changedLines fallback for an Edit: where the new text sits in the file (1-based lines); empty when absent.</summary>
function ChangedLines(const pFile, pNewString: string): TList<Integer>;
begin
  Result:= TList<Integer>.Create;
  if pNewString = '' then
    Exit;
  var Text: string:= TFile.ReadAllText(pFile, TEncoding.GetEncoding(LatinCodePage));
  var At: Integer:= Text.IndexOf(pNewString);
  if At >= 0 then
  begin
    var First: Integer:= CountLf(Text.Substring(0, At)) + 1;
    var Span: Integer:= CountLf(pNewString) + 1;
    for var I: Integer:= First to First + Span - 1 do
      Result.Add(I);
  end;
end;

/// <summary>The hook's projectDb: resolve-dbs --in first, then the _D-RAG folder next to a .dproj in the file's folder or up to 3 parents.</summary>
function ProjectDb(pFx: TC4Fx; const pFile: string): string;
begin
  Result:= '';
  var R: TDLProcResult:= TT3.Go(pFx, ['resolve-dbs', '--in', pFile, '--json'], False, ResolveTimeoutMs);
  if not R.TimedOut then
  begin
    var A: Integer:= R.StdOut.IndexOf('[');
    if A >= 0 then
    begin
      var V: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut.Substring(A));
      try
        if V is TJSONArray then
          for var E: TJSONValue in TJSONArray(V) do
            if (E is TJSONString) and TRegEx.IsMatch(TJSONString(E).Value, '[\\/]_D-RAG[\\/][^\\/]+\.sqlite$', [roIgnoreCase]) and TFile.Exists(TJSONString(E).Value) then
              Exit(TJSONString(E).Value);
      finally
        V.Free;
      end;
    end;
  end;
  var Dir: string:= TPath.GetDirectoryName(pFile);
  for var I: Integer:= 1 to WalkLevels do
  begin
    if TDirectory.Exists(Dir) then
      for var Dp: string in TDirectory.GetFiles(Dir, '*.dproj') do
      begin
        var Db: string:= TPath.Combine(TPath.Combine(Dir, '_D-RAG'), TPath.GetFileNameWithoutExtension(Dp) + '.sqlite');
        if TFile.Exists(Db) then
          Exit(Db);
      end;
    var Up: string:= TPath.GetDirectoryName(Dir);
    if (Up = '') or SameText(Up, Dir) then
      Break;
    Dir:= Up;
  end;
end;

function SevRank(const pSev: string): Integer;
begin
  Result:= IndexText(pSev, ['error', 'warning', 'info', 'hint']);
  if Result < 0 then
    Result:= UnknownRank;
end;

/// <summary>The port of draglint-post-edit.js: the payload JSON in, the hook's stdout out ('' = silent, exit 0).</summary>
function HookRun(pFx: TC4Fx; const pPayload, pKillSwitch: string; pLintTimeoutMs: Cardinal): string;  // dl:ok too-many-exit-points@e51f -- REVIEWED 2026-12-09 DTEST4F: each Exit is one bail() of draglint-post-edit.js; the 1:1 port keeps the hook own early-out shape
begin
  Result:= '';
  if (pKillSwitch = '1') or (pPayload.Trim = '') then
    Exit;
  var Data: TJSONValue:= TJSONObject.ParseJSONValue(pPayload);
  if Data is not TJSONObject then
  begin
    Data.Free;
    Exit;
  end;
  try
    var Fp: string:= '';
    for var K: string in ['tool_input.file_path', 'tool_input.filePath', 'tool_response.filePath', 'tool_response.file_path'] do
      if Fp = '' then
        Data.TryGetValue<string>(K, Fp);
    if (Fp = '') or not MatchText(TPath.GetExtension(Fp), ['.pas', '.dpr', '.dfm']) then
      Exit;
    if not TFile.Exists(TT3.Exe) or not TFile.Exists(Fp) then
      Exit;
    var Db: string:= ProjectDb(pFx, Fp);
    if Db = '' then
      Exit;
    var NewStr: string:= '';
    Data.TryGetValue<string>('tool_input.new_string', NewStr);
    var Lines: TList<Integer>:= ChangedLines(Fp, NewStr);
    try
      if Lines.Count = 0 then
        Exit;
      var L: TDLProcResult:= TT3.Go(pFx, ['lint', Fp, '--db', TT4fDb.Guard(Db), '--json'], False, pLintTimeoutMs);
      if L.TimedOut then
        Exit;
      var A: Integer:= L.StdOut.IndexOf('[');
      if A < 0 then
        Exit;
      var F: TJSONValue:= TJSONObject.ParseJSONValue(L.StdOut.Substring(A));
      try
        if F is not TJSONArray then
          Exit;
        var Hits: TList<TJSONValue>:= TList<TJSONValue>.Create;
        try  // dl:ok nested-try-depth@039e -- REVIEWED 2026-12-09 DTEST4F: one try-finally per owned resource (payload, line list, findings, hits) of the hook port
          for var E: TJSONValue in TJSONArray(F) do
          begin
            var N: Integer;
            if E.TryGetValue<Integer>('start_line', N) and Lines.Contains(N) then
              Hits.Add(E);
          end;
          if Hits.Count = 0 then
            Exit;
          Hits.Sort(TComparer<TJSONValue>.Construct(
            function(const pA, pB: TJSONValue): Integer
            begin
              var SA, SB: string;
              var LA, LB: Integer;
              pA.TryGetValue<string>('severity', SA);
              pB.TryGetValue<string>('severity', SB);
              pA.TryGetValue<Integer>('start_line', LA);
              pB.TryGetValue<Integer>('start_line', LB);
              Result:= SevRank(SA) - SevRank(SB);
              if Result = 0 then
                Result:= LA - LB;
            end));
          var Base: string:= TPath.GetFileName(Fp);
          var Shown: string:= '';
          for var I: Integer:= 0 to Min(Hits.Count, MaxShown) - 1 do
          begin
            var Col, Ln: Integer;
            var Sev, Rule, Msg: string;
            Hits[I].TryGetValue<Integer>('start_line', Ln);
            Hits[I].TryGetValue<Integer>('start_col', Col);
            Hits[I].TryGetValue<string>('severity', Sev);
            Hits[I].TryGetValue<string>('rule', Rule);
            Hits[I].TryGetValue<string>('message', Msg);
            Shown:= Shown + (if Shown = '' then '' else #10) + '  ' + Base + ':' + IntToStr(Ln) + ':' + IntToStr(Col) + ' [' + Sev + '] ' + Rule + ': ' + Msg;
          end;
          if Hits.Count > MaxShown then
            Shown:= Shown + #10'  ... +' + IntToStr(Hits.Count - MaxShown) + ' more on changed lines';
          var Hso: TJSONObject:= TJSONObject.Create;
          Hso.AddPair('hookEventName', 'PostToolUse');
          Hso.AddPair('additionalContext', 'drag-lint (project DB ' + TPath.GetFileName(Db) + '): ' + IntToStr(Hits.Count) + ' finding(s) on the lines you just changed in ' + Base + ':'#10 + Shown);
          var Outp: TJSONObject:= TJSONObject.Create;
          try
            Outp.AddPair('hookSpecificOutput', Hso);
            Outp.AddPair('suppressOutput', TJSONTrue.Create);
            Result:= Outp.ToJSON;
          finally
            Outp.Free;
          end;
        finally
          Hits.Free;
        end;
      finally
        F.Free;
      end;
    finally
      Lines.Free;
    end;
  finally
    Data.Free;
  end;
end;

procedure TDLT4fs9PostEditHookTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FSkip:= '';
  if (FileSearch('node.exe', GetEnvironmentVariable('PATH')) = '') or (FindHook = '') then
  begin
    FSkip:= 'SKIP: node or draglint-post-edit.js not present';
    Exit;
  end;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs9-postedit');
  try
    const Src = 'unit PEProbe;'#13#10'interface'#13#10'procedure A;'#13#10'procedure B;'#13#10'implementation'#13#10'uses SysUtils;'#13#10 +
      'procedure A;'#13#10'begin'#13#10'  raise Exception.Create(''a'');'#13#10'end;'#13#10 +
      'procedure B;'#13#10'begin'#13#10'  raise Exception.Create(''b'');'#13#10'end;'#13#10'end.'#13#10;
    Fx.Put('w\PEProbe.pas', Src);
    Fx.Put('w\probe.dproj', '<Project/>');
    TDirectory.CreateDirectory(Fx.P('w\_D-RAG'));
    TT3.Go(Fx, ['index', Fx.P('w'), '--db', TT4fDb.Guard(Fx.P('w\_D-RAG\probe.sqlite'))]);
    var PeFile: string:= Fx.P('w\PEProbe.pas');
    var Payload: TFunc<string, string>:= function(pNew: string): string
      begin
        var Ti: TJSONObject:= TJSONObject.Create;
        Ti.AddPair('file_path', PeFile);
        Ti.AddPair('old_string', 'x');
        Ti.AddPair('new_string', pNew);
        var Tr: TJSONObject:= TJSONObject.Create;
        Tr.AddPair('filePath', PeFile);
        var O: TJSONObject:= TJSONObject.Create;
        try
          O.AddPair('tool_name', 'Edit');
          O.AddPair('tool_input', Ti);
          O.AddPair('tool_response', Tr);
          Result:= O.ToJSON;
        finally
          O.Free;
        end;
      end;
    const LineA = '  raise Exception.Create(''a'');';
    const LineB = '  raise Exception.Create(''b'');';
    var OB: string:= HookRun(Fx, Payload(LineB), '', LintTimeoutMs);
    FRec.Add('H1 edit of line 13 reports line 13', TRegEx.IsMatch(OB, 'PEProbe\.pas:13:\d+ \[warning\] raise-bare-exception', [roIgnoreCase]), OB);
    FRec.Add('H2 ... and NOT the unchanged line 9 finding', not TRegEx.IsMatch(OB, 'PEProbe\.pas:9:', [roIgnoreCase]), OB);
    var OA: string:= HookRun(Fx, Payload(LineA), '', LintTimeoutMs);
    FRec.Add('H3 control: edit of line 9 reports line 9', TRegEx.IsMatch(OA, 'PEProbe\.pas:9:\d+ ', [roIgnoreCase]), OA);
    FRec.Add('H4 ... and NOT line 13', not TRegEx.IsMatch(OA, 'PEProbe\.pas:13:', [roIgnoreCase]), OA);
    var OOff: string:= HookRun(Fx, Payload(LineB), '1', LintTimeoutMs);
    FRec.Add('H5 kill switch DRAGLINT_POST_EDIT_OFF=1 is silent', OOff.Trim = '', OOff);
    var OTo: string:= HookRun(Fx, Payload(LineB), '', 1);
    FRec.Add('H6 lint timeout is silent (never blocks)', OTo.Trim = '', OTo);
    var ONone: string:= HookRun(Fx, Payload('no such text anywhere'), '', LintTimeoutMs);
    FRec.Add('H7 edit text not found in file -> silent', ONone.Trim = '', ONone);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs9PostEditHookTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs9PostEditHookTest.T1PostEditHookCheck(const pId: string);
begin
  if FSkip <> '' then
    Assert.Pass(FSkip);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1PostEditHookCheck', ['H1 edit of line 13 reports line 13', 'H2 ... and NOT the unchanged line 9 finding', 'H3 control: edit of line 9 reports line 9',
    'H4 ... and NOT line 13', 'H5 kill switch DRAGLINT_POST_EDIT_OFF=1 is silent', 'H6 lint timeout is silent (never blocks)', 'H7 edit text not found in file -> silent']);
  TDUnitX.RegisterTestFixture(TDLT4fs9PostEditHookTest);

end.
