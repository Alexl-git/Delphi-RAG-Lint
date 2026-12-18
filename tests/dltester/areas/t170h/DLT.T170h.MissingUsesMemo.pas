unit DLT.T170h.MissingUsesMemo;

/// <summary>Twin of run_missing_uses_memo.ps1 (PF2, wave 150): `lint-all` shares ONE store-wide memo of the unit-missing-from-uses bound-ref check (symbol id ->
/// declaring unit) across every file (TMissingUsesMemo) instead of re-reading the store per file. Fixture (generated like tests\autotest\tools\
/// new-missing-uses-fixture.ps1): System.pas, 10 declaring units uD00..uD09 with 40 functions each, 49 user units uU00..uU48 that use 4 declaring units on one
/// line; after the index every user unit whose number is a multiple of 5 loses its third uses entry from the TEXT. Checks: the fixture binds refs; the profile
/// prints the memo counters; lookups were made; store reads < lookups; store reads <= the distinct bound symbols; the findings are exactly 10 blanked units x 44
/// names; only the blanked units fire; uU00 lost uD03 so F3_0 names uD03.</summary>
/// <remarks>All 8 checks of the runner, one test case each (the ids are the runner's messages). The three counter checks are recorded only when the profile line
/// is present, as in the runner. Only a scratch folder is written; the index is a scratch DB. Category t170h.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T4fs8.Common;

type
  /// <summary>run_missing_uses_memo.ps1 twin.</summary>
  [TestFixture]
  [Category('t170h')]
  TDLT170hMissingUsesMemoTest = class
  strict private
    FRec: TS8Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test case per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1MissingUsesMemoCheck(const pId: string);
  end;

implementation

uses
  Winapi.Windows,
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.JSON,
  System.Generics.Collections,
  System.Generics.Defaults,
  System.RegularExpressions,
  DLT.Process,
  DLT.Json,
  DLT.WorkDir,
  DLT.T2c4.Common,
  DLT.T3s1.Common;

const
  CTimeoutMs = 900000;
  CFns = 40;
  CDeclUnits = 10;
  CUserUnits = 49;
  CBlankStep = 5;
  CMinDistinct = 100;
  CBlankedUnits = 10;
  CNameExtra = 4;
  CThirdIdx = 2;
  COffsets: array[0..3] of Integer = (0, 1, 3, 7);
  CManifest =
    '{ "settings": { "defaultPlatform": "Win64", "sizeGuardMB": 1500, "enginePath": "auto", "maxJobs": 1 }, "indexes": { "outDir": "out", "sections": [ ' +
    '{ "name": "SecMemo", "db": "f.sqlite", "include": ["src"] } ] } }';

procedure WriteUnit(const pSrcDir, pName, pText: string);
begin
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(pSrcDir, pName), pText);
end;

/// <summary>The distinct declaring-unit numbers a user unit uses, in the fixture's order (i, i+1, i+3, i+7 modulo 10).</summary>
function DeclsOf(pI: Integer): TArray<Integer>;
begin
  Result:= nil;
  for var Off: Integer in COffsets do
  begin
    var D: Integer:= (pI + Off) mod CDeclUnits;
    var Seen: Boolean:= False;
    for var E: Integer in Result do
      if E = D then
        Seen:= True;
    if not Seen then
      Result:= Result + [D];
  end;
end;

/// <summary>Writes the 60-unit fixture and returns the (unit file, declaring unit name) pairs whose uses entry is taken out of the text after the index.</summary>
function WriteSources(const pSrcDir: string): TArray<TArray<string>>;
begin
  Result:= nil;
  WriteUnit(pSrcDir, 'System.pas', 'unit System;'#10'interface'#10'implementation'#10'end.'#10);
  for var D: Integer:= 0 to CDeclUnits - 1 do
  begin
    var Decl: TStringBuilder:= TStringBuilder.Create;
    var Impl: TStringBuilder:= TStringBuilder.Create;
    try
      for var K: Integer:= 0 to CFns - 1 do
      begin
        Decl.Append(Format('function F%d_%d: Integer;'#10, [D, K]));
        Impl.Append(Format('function F%d_%d: Integer;'#10'begin'#10'  Result := %d;'#10'end;'#10, [D, K, K]));
      end;
      WriteUnit(pSrcDir, Format('uD%.2d.pas', [D]), Format('unit uD%.2d;'#10'interface'#10'type'#10'  TK%d = class'#10'  end;'#10'  TE%d = (e%da, e%db);'#10 +
        'const'#10'  C%d = %d;'#10, [D, D, D, D, D, D, D]) + Decl.ToString + 'implementation'#10 + Impl.ToString + 'end.'#10);
    finally
      Impl.Free;
      Decl.Free;
    end;
  end;
  for var I: Integer:= 0 to CUserUnits - 1 do
  begin
    var Ds: TArray<Integer>:= DeclsOf(I);
    var Body: TStringBuilder:= TStringBuilder.Create;
    var Vars: TStringBuilder:= TStringBuilder.Create;
    var UsesList: string:= '';
    try
      for var D: Integer in Ds do
      begin
        Body.Append(Format('  X := X + C%d;'#10'  K%d := nil;'#10'  E%d := e%da;'#10, [D, D, D, D]));
        for var K: Integer:= 0 to CFns - 1 do
          Body.Append(Format('  X := X + F%d_%d;'#10, [D, K]));
        Vars.Append(Format('  K%d: TK%d;'#10'  E%d: TE%d;'#10, [D, D, D, D]));
        UsesList:= UsesList + (if UsesList = '' then '' else ', ') + Format('uD%.2d', [D]);
      end;
      WriteUnit(pSrcDir, Format('uU%.2d.pas', [I]), Format('unit uU%.2d;'#10'interface'#10'function Run%d: Integer;'#10'implementation'#10'uses %s;'#10 +
        'function Run%d: Integer;'#10'var'#10'  X: Integer;'#10, [I, I, UsesList, I]) + Vars.ToString + 'begin'#10'  X := 0;'#10 + Body.ToString +
        '  Result := X;'#10'end;'#10'end.'#10);
    finally
      Vars.Free;
      Body.Free;
    end;
    if (I mod CBlankStep = 0) and (Length(Ds) > CThirdIdx) then
      Result:= Result + [[Format('uU%.2d.pas', [I]), Format('uD%.2d', [Ds[CThirdIdx]])]];
  end;
end;

procedure TDLT170hMissingUsesMemoTest.SetupFixture;
begin
  FRec:= TS8Rec.Create('T1MissingUsesMemoCheck');
  var Work: string:= TDLWorkDir.New('muse');
  try
    var Exe: string:= TT3.Exe;
    var SrcDir: string:= TPath.Combine(Work, 'src');
    TDirectory.CreateDirectory(SrcDir);
    var Blanks: TArray<TArray<string>>:= WriteSources(SrcDir);
    var Manifest: string:= TPath.Combine(Work, 'manifest.drag-lint.json');
    TFile.WriteAllText(Manifest, CManifest, TEncoding.ASCII);
    var Db: string:= TPath.Combine(Work, 'out\f.sqlite');
    TDLProcess.Run(Exe, ['index', '--all', '--config', Manifest, '--only', 'SecMemo', '--jobs', '1'], Work, CTimeoutMs);
    if not TFile.Exists(Db) then
      Assert.Fail('FATAL: the fixture index produced no DB: ' + Db);
    // take the entries out of the TEXT only: ', uDnn' -> '' keeps the line count
    for var B: TArray<string> in Blanks do
    begin
      var P: string:= TPath.Combine(SrcDir, B[0]);
      var T: string:= TFile.ReadAllText(P);
      var From: string:= ', ' + B[1];
      if not T.Contains(From) then
        Assert.Fail('FATAL: ' + B[0] + ' holds no ''' + From + '''');
      TFile.WriteAllText(P, T.Replace(From, ''), TEncoding.ASCII);
    end;
    // sql --json rows are POSITIONAL arrays
    var Q: TDLProcResult:= TDLProcess.Run(Exe, ['sql', '--db', Db, '--query',
      'select count(distinct r.symbol_id) from refs r join symbols s on s.id=r.symbol_id where r.symbol_id>0', '--json'], Work, CTimeoutMs);
    var Sq: TDLSqlResult:= TDLJson.Sql(Q.Both);
    var Distinct: Integer:= 0;
    if Length(Sq.Rows) > 0 then
      Distinct:= StrToIntDef(Sq.Rows[0][0], 0);
    FRec.Add('PRECONDITION: the fixture binds refs', Distinct > CMinDistinct, 'distinct bound symbols=' + IntToStr(Distinct));

    SetEnvironmentVariable('DRAGLINT_PROFILE', '1');
    var R: TDLProcResult;
    try
      R:= TDLProcess.Run(Exe, ['lint-all', '--db', Db, '--rule', 'unit-missing-from-uses', '--json'], Work, CTimeoutMs);
    finally
      SetEnvironmentVariable('DRAGLINT_PROFILE', nil);
    end;
    var M: TMatch:= TRegEx.Match(R.StdErr, 'missing-uses memo\s+(\d+) bound-ref lookup\(s\), (\d+) store read\(s\)');
    FRec.Add('the profile prints the memo counters', M.Success);
    if M.Success then
    begin
      var Look: Int64:= StrToInt64(M.Groups[1].Value);
      var Reads: Int64:= StrToInt64(M.Groups[2].Value);
      FRec.Add('lookups were made (the bound-ref path ran)', Look > 0, 'lookups=' + IntToStr(Look));
      // positive control: a per-file memo (the base) reads once per symbol per FILE -> reads = lookups
      FRec.Add('store reads < lookups (shared across files)', Reads < Look, 'reads=' + IntToStr(Reads) + ' lookups=' + IntToStr(Look));
      FRec.Add('store reads <= distinct bound symbols (one per symbol per run)', Reads <= Distinct, 'reads=' + IntToStr(Reads) + ' distinct=' + IntToStr(Distinct));
    end;

    var Files: TList<string>:= TList<string>.Create;
    try
      var Count: Integer:= 0;
      var U00: Integer:= 0;
      var V: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut);
      try
        if V is TJSONArray then
          for var It: TJSONValue in TJSONArray(V) do
            if (It is TJSONObject) and (TJSONObject(It).GetValue<string>('rule', '') = 'unit-missing-from-uses') then
            begin
              Inc(Count);
              var FP: string:= TJSONObject(It).GetValue<string>('file_path', '');
              var Nm: string:= ExtractFileName(FP.Replace('/', '\'));
              if not Files.Contains(Nm) then
                Files.Add(Nm);
              if TRegEx.IsMatch(FP, 'uU00\.pas$') and TRegEx.IsMatch(TJSONObject(It).GetValue<string>('message', ''), '''F3_0'' is declared in unit uD03') then
                Inc(U00);
            end;
      finally
        V.Free;
      end;
      var Want: Integer:= CBlankedUnits * (CFns + CNameExtra);
      FRec.Add('findings: 10 blanked units x ' + IntToStr(CFns + CNameExtra) + ' names', Count = Want, 'got=' + IntToStr(Count) + ' want=' + IntToStr(Want));
      Files.Sort(TComparer<string>.Construct(
        function(const pA, pB: string): Integer
        begin
          Result:= CompareStr(pA, pB);
        end));
      var Exp: string:= '';
      for var N: Integer:= 0 to CBlankedUnits - 1 do
        Exp:= Exp + (if Exp = '' then '' else ',') + Format('uU%.2d.pas', [N * CBlankStep]);
      FRec.Add('NEG: only the blanked units fire', string.Join(',', Files.ToArray) = Exp, string.Join(',', Files.ToArray));
      FRec.Add('uU00 lost uD03 -> F3_0 names uD03', U00 = 1);
    finally
      Files.Free;
    end;
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure TDLT170hMissingUsesMemoTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170hMissingUsesMemoTest.T1MissingUsesMemoCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1MissingUsesMemoCheck', ['PRECONDITION: the fixture binds refs', 'the profile prints the memo counters',
    'lookups were made (the bound-ref path ran)', 'store reads < lookups (shared across files)',
    'store reads <= distinct bound symbols (one per symbol per run)', 'findings: 10 blanked units x 44 names', 'NEG: only the blanked units fire',
    'uU00 lost uD03 -> F3_0 names uD03']);
  TDUnitX.RegisterTestFixture(TDLT170hMissingUsesMemoTest);

end.
