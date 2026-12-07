unit DLT.T4cs4.RenameDfmSkipped;

/// <summary>Twin of run_rename_dfm_skipped.ps1 (W5-D item 4): `rename` REPORTS the form files it leaves alone. Renaming TForm1.Button1Click prints one `drag-lint: note: &lt;file&gt; ...` line on STDERR per skipped form (Unit3.dfm: binary descendant; Unit4.dfm: text .dfm not in the index), no note for the indexed descendant Unit6.dfm (rewritten) or the unrelated binary Unit5.dfm, in --json, dry-run and legacy --qname --dry-run forms; stdout stays a bare edit array; a rename touching no .dfm prints no note; --apply refuses with [dfm-not-rewritten] and writes nothing.</summary>
/// <remarks>23 runner checks (index, 3 modes x 5, 2 json, 2 Helper controls, 3 apply) -> 23 tests, 1:1; the per-mode ids are built from the mode names like the runner's. The fixture does not compile, so the child runs with DRAGLINT_RENAME_TEST_UNGATED=1 (set for this fixture's runs and restored afterwards). Spawned engine, stdout and stderr kept apart. Category t4cs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_rename_dfm_skipped.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs4')]
  TDLT4cs4RenameDfmSkippedTest = class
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
    procedure T1RenameDfmCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.JSON,
  Winapi.Windows,
  DLT.Process,
  DLT.T3s1.Common;

type
  /// <summary>One rename mode of the runner's foreach.</summary>
  TS4Mode = record
    Name: string;
    Args: TArray<string>;
  end;

const
  ID_INDEX = 'index exits 0';
  ID_JSON_ARRAY = '--json stdout is still a bare edit array';
  ID_JSON_U6 = '--json rewrites Unit6.dfm (indexed descendant)';
  ID_HELPER_EXIT = 'CONTROL Helper rename exits 0';
  ID_HELPER_NONOTE = 'CONTROL Helper rename: no note';
  ID_APPLY_REFUSES = '--apply refuses (lane 144: a form that no longer loads is no compile error), exit 2, naming [dfm-not-rewritten]';
  ID_APPLY_U4 = '--apply leaves Unit4.dfm (unindexed) as it was';
  ID_APPLY_U6 = '--apply wrote nothing: Unit6.dfm as it was';
  ENV_UNGATED = 'DRAGLINT_RENAME_TEST_UNGATED';
  BTN = 'Unit1.TForm1.Button1Click';

function Modes: TArray<TS4Mode>;
begin
  SetLength(Result, 3);  // dl:ok magic-literal@84f2 -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
  Result[0].Name:= '--json';
  Result[0].Args:= ['--kind', 'symbol', '--name', BTN, '--to', 'OkClick', '--json'];
  Result[1].Name:= 'dry run';
  Result[1].Args:= ['--kind', 'symbol', '--name', BTN, '--to', 'OkClick'];
  Result[2].Name:= 'legacy';
  Result[2].Args:= ['--qname', BTN, '--to', 'OkClick', '--dry-run'];
end;

function IdExit(const pMode: string): string;
begin
  Result:= pMode + ' exits 0';
end;

function IdU3(const pMode: string): string;
begin
  Result:= pMode + ' notes Unit3.dfm (binary descendant form)';
end;

function IdU4(const pMode: string): string;
begin
  Result:= pMode + ' notes Unit4.dfm (not in the index)';
end;

function IdU6(const pMode: string): string;
begin
  Result:= pMode + ' CONTROL no note for Unit6.dfm (indexed text, rewritten)';
end;

function IdU5(const pMode: string): string;
begin
  Result:= pMode + ' CONTROL no note for Unit5.dfm (unrelated form)';
end;

/// <summary>All check ids in the runner's order.</summary>
function AllIds: TArray<string>;
begin
  Result:= [ID_INDEX];
  for var M: TS4Mode in Modes do
  begin
    Result:= Result + [IdExit(M.Name), IdU3(M.Name), IdU4(M.Name), IdU6(M.Name), IdU5(M.Name)];
    if M.Name = '--json' then
      Result:= Result + [ID_JSON_ARRAY, ID_JSON_U6];
  end;
  Result:= Result + [ID_HELPER_EXIT, ID_HELPER_NONOTE, ID_APPLY_REFUSES, ID_APPLY_U4, ID_APPLY_U6];
end;

/// <summary>The runner's Write-BinaryDfm: a minimal binary form stream with one OnClick handler.</summary>
procedure WriteBinaryDfm(const pPath, pCls, pObj, pHandler: string);
begin
  var Ms: TMemoryStream:= TMemoryStream.Create;
  try
    var Put: TProc<TBytes>:= procedure(pB: TBytes)
      begin
        if Length(pB) > 0 then
          Ms.WriteBuffer(pB[0], Length(pB));
      end;
    var One: TFunc<Byte, TBytes>:= function(pV: Byte): TBytes
      begin
        Result:= [pV];
      end;
    Put([$FF, $0A, $00]);  // dl:ok magic-literal@dcaf -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
    Put(TEncoding.ASCII.GetBytes(pCls.ToUpper));
    Put(One(0));
    Put([$30, $10, 0, 0, 0, 0]);  // dl:ok magic-literal@6f74 -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
    Put(TEncoding.ASCII.GetBytes('TPF0'));
    Put(One(Length(pCls)));
    Put(TEncoding.ASCII.GetBytes(pCls));
    Put(One(Length(pObj)));
    Put(TEncoding.ASCII.GetBytes(pObj));
    Put(One(7));  // dl:ok magic-literal@b742 -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
    Put(TEncoding.ASCII.GetBytes('OnClick'));
    Put(One(7));  // dl:ok magic-literal@b742 -- REVIEWED 2026-12-06 DTEST4C: expected count or literal copied 1:1 from the runner check this test twins
    Put(One(Length(pHandler)));
    Put(TEncoding.ASCII.GetBytes(pHandler));
    Put([0, 0]);
    Ms.SaveToFile(pPath);  // dl:ok default-encoding-io@ce69 -- REVIEWED 2026-12-06 DTEST4C: a binary form stream (SaveToFile of a TMemoryStream), no text encoding applies
  finally
    Ms.Free;
  end;
end;

function FormUnit(const pUnit, pCls, pParent, pMembers: string): string;
begin
  Result:= 'unit ' + pUnit + ';'#10#10'interface'#10#10'uses'#10'  Classes' + (if pParent = 'TForm1' then ', Unit1' else '')
    + ';'#10#10'type'#10'  ' + pCls + ' = class(' + pParent + ')'#10 + pMembers + '  end;'#10#10'implementation'#10#10'end.'#10;
end;

function TextDfm(const pObj, pCls, pKw: string): string;
begin
  Result:= pKw + ' ' + pObj + ': ' + pCls + #10'  Left = 0'#10'  object Button1: TButton'#10'    OnClick = Button1Click'#10'  end'#10'end'#10;
end;

/// <summary>The stderr lines that are `drag-lint: note: ` notes.</summary>
function Notes(const pErr: string): TArray<string>;
begin
  Result:= nil;
  for var L: string in pErr.Replace(#13#10, #10).Split([#10]) do
    if C4Rx(L, '^drag-lint: note: ') then
      Result:= Result + [L];
end;

function CountNotes(const pNotes: TArray<string>; const pFileRx: string; const pAlso: string = ''): Integer;
begin
  Result:= 0;
  for var N: string in pNotes do
    if C4Rx(N, pFileRx) and ((pAlso = '') or C4Rx(N, pAlso)) then
      Inc(Result);
end;

procedure TDLT4cs4RenameDfmSkippedTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Saved: string:= GetEnvironmentVariable(ENV_UNGATED);
  SetEnvironmentVariable(PChar(ENV_UNGATED), '1');
  var Fx: TC4Fx:= TC4Fx.Create('t4cs4renamedfm');
  try
    var Dir: string:= Fx.P('P');
    var Src: string:= TPath.Combine(Dir, 'src');
    Fx.Put('P\src\Unit1.pas', '''
      unit Unit1;
      interface
      uses
        Classes;
      type
        TForm1 = class(TComponent)
        published
          procedure Button1Click(Sender: TObject);
          procedure Helper;
        end;
      implementation
      procedure TForm1.Button1Click(Sender: TObject);
      begin
        Helper;
      end;
      procedure TForm1.Helper;
      begin
      end;
      end.
      ''');
    Fx.Put('P\src\Unit1.dfm', TextDfm('Form1', 'TForm1', 'object'));
    Fx.Put('P\src\Unit3.pas', FormUnit('Unit3', 'TForm3', 'TForm1', ''));
    WriteBinaryDfm(TPath.Combine(Src, 'Unit3.dfm'), 'TForm3', 'Form3', 'Button1Click');
    Fx.Put('P\src\Unit4.pas', FormUnit('Unit4', 'TForm4', 'TForm1', ''));
    Fx.Put('P\src\Unit6.pas', FormUnit('Unit6', 'TForm6', 'TForm1', ''));
    Fx.Put('P\src\Unit6.dfm', TextDfm('Form6', 'TForm6', 'inherited'));
    Fx.Put('P\src\Unit5.pas', FormUnit('Unit5', 'TForm5', 'TComponent', '  published'#10'    procedure Button1Click(Sender: TObject);'#10));
    WriteBinaryDfm(TPath.Combine(Src, 'Unit5.dfm'), 'TForm5', 'Form5', 'Button1Click');
    Fx.Cwd:= Dir;
    var Db: string:= TPath.Combine(Dir, 'idx.sqlite');
    var Ix: TDLProcResult:= TT3.Go(Fx, ['index', Src, '--db', Db]);
    FRec.Add(ID_INDEX, Ix.ExitCode = 0, 'exit=' + IntToStr(Ix.ExitCode));
    // Unit4.dfm appears after indexing: on disk, not in the index.
    Fx.Put('P\src\Unit4.dfm', TextDfm('Form4', 'TForm4', 'inherited'));
    var Rename: TFunc<TArray<string>, TDLProcResult>:= function(pArgs: TArray<string>): TDLProcResult
      begin
        var A: TArray<string>:= ['rename'];
        A:= A + pArgs + ['--db', Db, '--library-db', 'none'];
        Result:= TT3.Go(Fx, A);
      end;
    for var M: TS4Mode in Modes do
    begin
      var R: TDLProcResult:= Rename(M.Args);
      var N: TArray<string>:= Notes(R.StdErr);
      var Joined: string:= string.Join(' | ', N);
      FRec.Add(IdExit(M.Name), R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode) + ' ' + R.StdOut + ' ' + R.StdErr);
      FRec.Add(IdU3(M.Name), CountNotes(N, 'Unit3\.dfm', 'binary') = 1, Joined);
      FRec.Add(IdU4(M.Name), CountNotes(N, 'Unit4\.dfm', 'not in the index') = 1, Joined);
      FRec.Add(IdU6(M.Name), CountNotes(N, 'Unit6\.dfm') = 0, Joined);
      FRec.Add(IdU5(M.Name), CountNotes(N, 'Unit5\.dfm') = 0, Joined);
      if M.Name = '--json' then
      begin
        var J: TJSONValue:= TJSONObject.ParseJSONValue(R.StdOut);
        try
          var EditCount: Integer:= (if J is TJSONArray then TJSONArray(J).Count else 0);
          var U6: Integer:= 0;
          if J is TJSONArray then
            for var E: TJSONValue in TJSONArray(J) do
              if C4Rx(C4Str(E, 'file'), 'Unit6\.dfm$') then
                Inc(U6);
          FRec.Add(ID_JSON_ARRAY, EditCount > 0, R.StdOut);
          FRec.Add(ID_JSON_U6, U6 = 1, '');
        finally
          J.Free;
        end;
      end;
    end;
    var H: TDLProcResult:= Rename(['--kind', 'symbol', '--name', 'Unit1.TForm1.Helper', '--to', 'Helper2', '--json']);
    FRec.Add(ID_HELPER_EXIT, H.ExitCode = 0, 'exit=' + IntToStr(H.ExitCode));
    FRec.Add(ID_HELPER_NONOTE, Length(Notes(H.StdErr)) = 0, H.StdErr);
    var A: TDLProcResult:= Rename(['--kind', 'symbol', '--name', BTN, '--to', 'OkClick', '--apply', '--no-backup']);
    FRec.Add(ID_APPLY_REFUSES, (A.ExitCode = 2) and A.StdOut.Contains('refused [dfm-not-rewritten]'), 'exit=' + IntToStr(A.ExitCode) + ' ' + A.StdOut + ' ' + A.StdErr);
    FRec.Add(ID_APPLY_U4, TFile.ReadAllText(TPath.Combine(Src, 'Unit4.dfm')).Contains('OnClick = Button1Click'), '');
    FRec.Add(ID_APPLY_U6, TFile.ReadAllText(TPath.Combine(Src, 'Unit6.dfm')).Contains('OnClick = Button1Click'), '');
  finally
    Fx.Free;
    if Saved = '' then
      SetEnvironmentVariable(PChar(ENV_UNGATED), nil)
    else
      SetEnvironmentVariable(PChar(ENV_UNGATED), PChar(Saved));
  end;
end;

procedure TDLT4cs4RenameDfmSkippedTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs4RenameDfmSkippedTest.T1RenameDfmCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1RenameDfmCheck', AllIds);
  TDUnitX.RegisterTestFixture(TDLT4cs4RenameDfmSkippedTest);

end.
