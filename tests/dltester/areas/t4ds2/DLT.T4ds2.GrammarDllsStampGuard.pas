unit DLT.T4ds2.GrammarDllsStampGuard;

/// <summary>Twin of run_grammar_dlls_stamp_guard.ps1 (151 GD): schema_meta grammar_dlls and the `info` grammar_dlls_differ verdict. Two private engine copies differ ONLY in tree-sitter-dfm.dll's bytes (B = A plus 16 trailing bytes): G1 an index run with A stores a stamp equal to the loaded DLLs (differ false) naming all three DLLs; G2 positive control: info from B on A's index says differ true and the text names DIFFERS and the --rebuild remedy; G5 the verdict is unchanged by a difference (detection, not invalidation); G3 an incremental index with B notes the difference on stderr and does NOT relabel the stamp; G4 `index --rebuild` with B stamps B.</summary>
/// <remarks>9 runner checks -> 9 tests, 1:1 (ids = the runner's Check names). The two engine copies (exe, all DLLs, rules\) are made under the fixture scratch folder from the lane engine (TT3.Exe) and spawned by path through TDLProcess; the lane engine itself is never modified. Category t4ds2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_grammar_dlls_stamp_guard.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds2')]
  TDLT4ds2GrammarDllsStampGuardTest = class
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
    procedure T1StampCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.IOUtils,
  System.JSON,
  DLT.Process,
  DLT.T4ds2.Common;

const
  ID_G1_STAMP = 'G1 stamp recorded and equals the loaded DLLs';
  ID_G1_NAMES = 'G1 stamp names all three DLLs';
  ID_G2_DIFFER = 'G2 POSITIVE CONTROL: other dfm DLL -> differ true';
  ID_G2_TEXT = 'G2 text names DIFFERS + rebuild remedy';
  ID_G5 = 'G5 verdict not changed by the difference';
  ID_G3_NOTE = 'G3 incremental run with B notes the difference';
  ID_G3_KEEP = 'G3 incremental run does not relabel (stamp still A''s)';
  ID_G4 = 'G4 --rebuild with B stamps B';
  STAMP_RX = 'tree-sitter\.dll=\d+:[0-9a-f]{16};tree-sitter-delphi13\.dll=\d+:[0-9a-f]{16};tree-sitter-dfm\.dll=\d+:[0-9a-f]{16}$';

type
  /// <summary>The fields of indexes[0] of `info --json` the runner reads.</summary>
  TInfo = record
    Stored: string;
    Loaded: string;
    Differ: string;
    Verdict: string;
    Raw: string;
  end;

/// <summary>The runner's Info function: `info --json --db` of one engine copy, indexes[0].</summary>
function Info(const pExe, pDb, pCwd: string): TInfo;
begin
  Result:= Default(TInfo);
  var Txt: string:= TDLProcess.Run(pExe, ['info', '--json', '--db', pDb], pCwd, 120000).StdOut;  // dl:ok large-magic-number@5b85, magic-literal@5b85 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
  var B: Integer:= Txt.IndexOf('{');
  if B < 0 then
    Exit;
  var J: TJSONValue:= TJSONObject.ParseJSONValue(Txt.Substring(B));
  try
    var Ix: TJSONValue:= (if J <> nil then J.FindValue('indexes') else nil);
    if (Ix is TJSONArray) and (TJSONArray(Ix).Count > 0) then
    begin
      var R: TJSONValue:= TJSONArray(Ix).Items[0];
      Result.Stored:= TT4s2.Fld(R, 'grammar_dlls_stored');
      Result.Loaded:= TT4s2.Fld(R, 'grammar_dlls_loaded');
      Result.Differ:= TT4s2.Fld(R, 'grammar_dlls_differ');
      Result.Verdict:= TT4s2.Fld(R, 'verdict');
      Result.Raw:= R.ToJSON;
    end;
  finally
    J.Free;
  end;
end;

procedure TDLT4ds2GrammarDllsStampGuardTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds2dllstamp');
  try
    var DirA: string:= Fx.P('A');
    var DirB: string:= Fx.P('B');
    TT4s2.CopyEngine(DirA);
    TT4s2.CopyEngine(DirB);
    // B's dfm DLL = A's plus 16 trailing bytes: still loads (PE overlay), other content hash
    var Tail: TBytes:= nil;
    for var I: Integer:= 1 to 16 do  // dl:ok magic-literal@75c2 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
      Tail:= Tail + [Byte(I)];
    var Fs: TFileStream:= TFileStream.Create(TPath.Combine(DirB, 'tree-sitter-dfm.dll'), fmOpenReadWrite);
    try
      Fs.Seek(0, soEnd);
      Fs.WriteBuffer(Tail, Length(Tail));
    finally
      Fs.Free;
    end;
    var ExeA: string:= TPath.Combine(DirA, 'drag-lint.exe');
    var ExeB: string:= TPath.Combine(DirB, 'drag-lint.exe');
    var Cwd: string:= Fx.P('cwd');
    TDirectory.CreateDirectory(Cwd);
    Fx.Put('fx\U.pas', 'unit U;'#13#10'interface'#13#10'procedure P;'#13#10'implementation'#13#10'procedure P;'#13#10'begin'#13#10'end;'#13#10'end.'#13#10);
    Fx.Put('fx\U.dfm', 'object F: TForm'#13#10'  Caption = ''x'''#13#10'end'#13#10);
    var Db: string:= Fx.P('fx.sqlite');
    TDLProcess.Run(ExeA, ['index', Fx.P('fx'), '--db', Db], Cwd, 180000);  // dl:ok large-magic-number@3cf0, magic-literal@3cf0 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
    var Ia: TInfo:= Info(ExeA, Db, Cwd);
    FRec.Add(ID_G1_STAMP, (Ia.Stored <> '') and (Ia.Stored = Ia.Loaded) and (Ia.Differ <> 'true'), Ia.Raw);
    FRec.Add(ID_G1_NAMES, C4Rx(Ia.Stored, STAMP_RX), Ia.Stored);
    var Ib: TInfo:= Info(ExeB, Db, Cwd);
    FRec.Add(ID_G2_DIFFER, Ib.Differ = 'true', Ib.Raw);
    var Txt: string:= TDLProcess.Run(ExeB, ['info', '--db', Db], Cwd, 120000).StdOut;  // dl:ok large-magic-number@2ac1, magic-literal@2ac1 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
    FRec.Add(ID_G2_TEXT, Txt.Contains('grammar: DIFFERS') and Txt.Contains('index --rebuild'), Txt);
    FRec.Add(ID_G5, Ib.Verdict = Ia.Verdict, Ia.Verdict + ' vs ' + Ib.Verdict);
    TFile.AppendAllText(Fx.P('fx\U.pas'), #13#10, TEncoding.ASCII);
    var Err: string:= TDLProcess.Run(ExeB, ['index', Fx.P('fx'), '--db', Db], Cwd, 180000).Both;  // dl:ok large-magic-number@53ff, magic-literal@53ff -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
    FRec.Add(ID_G3_NOTE, Err.Contains('other tree-sitter DLLs'), Err);
    FRec.Add(ID_G3_KEEP, (Info(ExeA, Db, Cwd).Differ = 'false') and (Info(ExeB, Db, Cwd).Differ = 'true'), '');
    TDLProcess.Run(ExeB, ['index', Fx.P('fx'), '--db', Db, '--rebuild'], Cwd, 180000);  // dl:ok large-magic-number@5f51, magic-literal@5f51 -- REVIEWED 2026-12-06 DTEST4D: expected fixture line number or literal copied from the runner check
    FRec.Add(ID_G4, (Info(ExeB, Db, Cwd).Differ = 'false') and (Info(ExeA, Db, Cwd).Differ = 'true'), '');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds2GrammarDllsStampGuardTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds2GrammarDllsStampGuardTest.T1StampCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1StampCheck', [ID_G1_STAMP, ID_G1_NAMES, ID_G2_DIFFER, ID_G2_TEXT, ID_G5, ID_G3_NOTE, ID_G3_KEEP, ID_G4]);
  TDUnitX.RegisterTestFixture(TDLT4ds2GrammarDllsStampGuardTest);

end.
