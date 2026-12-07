unit DLT.T4cs4.QueryNotesOutOfClosure;

/// <summary>Twin of run_query_notes_out_of_closure.ps1 (Gitea drag-lint#8, #27): a QUERY against a project index that holds rows outside its compile closure prints the out-of-closure note even when the index is current, names the count (2) and --rebuild, as ONE whole line before the first stdout line in a single merged handle; unit-usage prints it too; stdout alone carries no note; a stale index prints the older "of those" sentence once and not the new one; a single-project DB prints no note; --rebuild clears it.</summary>
/// <remarks>14 runner checks -> 14 tests, 1:1. The ordering checks need stdout and stderr on ONE OS handle, so those calls go through S4RunMerged (the runner's `cmd /c exe args &gt; log 2&gt;&amp;1`); the stdout-only control uses a normal capture. Category t4cs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_query_notes_out_of_closure.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs4')]
  TDLT4cs4QueryNotesOutOfClosureTest = class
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
    procedure T1NotesCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.RegularExpressions,
  Winapi.Windows,
  DLT.T3s1.Common,
  DLT.T4cs4.Common;

const
  MTIME_TICK_MS = 1100;
  LOG_SUFFIX_LEN = 8;
  NEW_NOTE = '^drag-lint: note: (\d+) indexed file\(s\) lie OUTSIDE this project.s compile closure and may appear in answers\. .*--rebuild\s*$';
  OLD_NOTE = '^drag-lint: note: \d+ of those indexed file\(s\) lie OUTSIDE.*--rebuild\s*$';
  ID_SEED2 = 'seed: P2 indexes';
  ID_SEED1 = 'seed: P1 indexes';
  ID_SEED1B = 'seed: P1 again stamps out_of_closure_count';
  ID_1 = '1. the out-of-closure note is printed on a current index';
  ID_2 = '2. it names exactly P2''s two rows';
  ID_3 = '3. the note is whole and precedes the first stdout line';
  ID_4 = '4. unit-usage prints the note too';
  ID_5 = '5. CONTROL: stdout has the answer and no note text';
  ID_6 = '6. CONTROL: the stale "of those" sentence is printed';
  ID_6B = '6b. CONTROL: and the current-index sentence is NOT added to it';
  ID_6C = '6c. the stale "of those" note is one whole line before the results (#27)';
  ID_7 = '7. CONTROL: no out-of-closure note';
  ID_RB = 'rebuild: exit 0';
  ID_8 = '8. CONTROL: after --rebuild the note is gone';

type
  /// <summary>The merged output of one run and its exit code.</summary>
  TS4Cap = record
    Out: string;
    Code: Integer;
  end;

/// <summary>The runner's RunCap: one handle for both streams.</summary>
function RunCap(pFx: TC4Fx; const pArgs: array of string): TS4Cap;
begin
  var Log: string:= pFx.P('run-' + TGUID.NewGuid.ToString.Substring(1, LOG_SUFFIX_LEN) + '.log');
  Result.Code:= S4RunMerged(TT3.Exe, pArgs, pFx.Work, Log);
  Result.Out:= (if TFile.Exists(Log) then TFile.ReadAllText(Log) else '');
end;

/// <summary>The lines of a text (CRLF or LF).</summary>
function LinesOf(const pText: string): TArray<string>;
begin
  Result:= pText.Replace(#13#10, #10).Split([#10]);
end;

/// <summary>Number of lines matching a pattern.</summary>
function CountLines(const pText, pRx: string): Integer;
begin
  Result:= 0;
  for var L: string in LinesOf(pText) do
    if C4Rx(L, pRx) then
      Inc(Result);
end;

/// <summary>The runner's loop: index of the first line matching pNote and of the first line holding TThingA1.</summary>
procedure FirstIdx(const pText, pNote: string; out pNoteIdx, pOutIdx: Integer);
begin
  pNoteIdx:= -1;
  pOutIdx:= -1;
  var Ls: TArray<string>:= LinesOf(pText);
  for var I: Integer:= 0 to High(Ls) do
  begin
    if (pNoteIdx < 0) and C4Rx(Ls[I], pNote) then
      pNoteIdx:= I;
    if (pOutIdx < 0) and C4Rx(Ls[I], 'TThingA1') then
      pOutIdx:= I;
  end;
end;

procedure TDLT4cs4QueryNotesOutOfClosureTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs4notes');
  try
    Fx.Put('a\P1.dpr', '''
      program P1;
      uses
        UnitA1 in 'UnitA1.pas',
        UnitA2 in 'UnitA2.pas';
      begin
      end.
      ''');
    Fx.Put('a\UnitA1.pas', '''
      unit UnitA1;
      interface
      type
        TThingA1 = class
        public
          procedure DoA1;
        end;
      implementation
      procedure TThingA1.DoA1;
      begin
      end;
      end.
      ''');
    Fx.Put('a\UnitA2.pas', '''
      unit UnitA2;
      interface
      uses UnitA1;
      procedure UseA1(const T: TThingA1);
      implementation
      procedure UseA1(const T: TThingA1);
      begin
        T.DoA1;
      end;
      end.
      ''');
    Fx.Put('b\P2.dpr', '''
      program P2;
      uses
        UnitB1 in 'UnitB1.pas';
      begin
      end.
      ''');
    Fx.Put('b\UnitB1.pas', '''
      unit UnitB1;
      interface
      implementation
      end.
      ''');
    var Db: string:= Fx.P('x.sqlite');
    var P1: string:= Fx.P('a\P1.dpr');
    var S2: TS4Cap:= RunCap(Fx, ['index', Fx.P('b'), '--db', Db]);
    FRec.Add(ID_SEED2, S2.Code = 0, 'exit=' + IntToStr(S2.Code));
    var S1: TS4Cap:= RunCap(Fx, ['index', '--project', P1, '--db', Db]);
    FRec.Add(ID_SEED1, S1.Code = 0, 'exit=' + IntToStr(S1.Code));
    var S1b: TS4Cap:= RunCap(Fx, ['index', '--project', P1, '--db', Db]);
    FRec.Add(ID_SEED1B, C4Rx(S1b.Out, '(?m)^scope: 2 indexed file\(s\) are outside'), 'out=' + S1b.Out);
    var Q: TS4Cap:= RunCap(Fx, ['query', '--name', 'TThingA1', '--db', Db, '--exact']);
    var NoteIdx, FirstOut: Integer;
    FirstIdx(Q.Out, NEW_NOTE, NoteIdx, FirstOut);
    FRec.Add(ID_1, NoteIdx >= 0, 'pre-fix build prints nothing');
    var N: Integer:= 0;
    if NoteIdx >= 0 then
    begin
      var M: TMatch:= TRegEx.Match(LinesOf(Q.Out)[NoteIdx], NEW_NOTE, [roIgnoreCase]);
      if M.Success then
        N:= StrToIntDef(M.Groups[1].Value, 0);
    end;
    FRec.Add(ID_2, N = 2, 'count=' + IntToStr(N));
    FRec.Add(ID_3, (NoteIdx >= 0) and (FirstOut > NoteIdx) and not C4Rx(LinesOf(Q.Out)[FirstOut], 'note:'),
      'noteIdx=' + IntToStr(NoteIdx) + ' firstOut=' + IntToStr(FirstOut));
    var U: TS4Cap:= RunCap(Fx, ['query', 'unit-usage', '--unit', 'UnitA1', '--db', Db]);
    FRec.Add(ID_4, CountLines(U.Out, NEW_NOTE) = 1, U.Out);
    var So: string:= TT3.Go(Fx, ['query', '--name', 'TThingA1', '--db', Db, '--exact']).StdOut;
    FRec.Add(ID_5, C4Rx(So, 'TThingA1') and not C4Rx(So, 'note:'), 'out=' + So);
    Sleep(MTIME_TICK_MS);
    var B1: string:= Fx.P('b\UnitB1.pas');
    Fx.Put('b\UnitB1.pas', TFile.ReadAllText(B1) + #13#10'{ touched }'#13#10);
    var St: TS4Cap:= RunCap(Fx, ['query', '--name', 'TThingA1', '--db', Db, '--exact']);
    FRec.Add(ID_6, C4Rx(St.Out, 'of those indexed file\(s\) lie OUTSIDE'), St.Out);
    FRec.Add(ID_6B, CountLines(St.Out, NEW_NOTE) = 0, St.Out);
    var OfIdx, StOut: Integer;
    FirstIdx(St.Out, OLD_NOTE, OfIdx, StOut);
    FRec.Add(ID_6C, (OfIdx >= 0) and (StOut > OfIdx), 'ofIdx=' + IntToStr(OfIdx) + ' firstOut=' + IntToStr(StOut));
    var DbSolo: string:= Fx.P('solo.sqlite');
    RunCap(Fx, ['index', '--project', P1, '--db', DbSolo]);
    var Solo: TS4Cap:= RunCap(Fx, ['query', '--name', 'TThingA1', '--db', DbSolo, '--exact']);
    FRec.Add(ID_7, not C4Rx(Solo.Out, 'OUTSIDE'), 'out=' + Solo.Out);
    var Rb: TS4Cap:= RunCap(Fx, ['index', '--project', P1, '--db', Db, '--rebuild']);
    FRec.Add(ID_RB, Rb.Code = 0, 'exit=' + IntToStr(Rb.Code));
    var After: TS4Cap:= RunCap(Fx, ['query', '--name', 'TThingA1', '--db', Db, '--exact']);
    FRec.Add(ID_8, not C4Rx(After.Out, 'OUTSIDE'), 'out=' + After.Out);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs4QueryNotesOutOfClosureTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs4QueryNotesOutOfClosureTest.T1NotesCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1NotesCheck', [ID_SEED2, ID_SEED1, ID_SEED1B, ID_1, ID_2, ID_3, ID_4, ID_5, ID_6, ID_6B, ID_6C, ID_7, ID_RB, ID_8]);
  TDUnitX.RegisterTestFixture(TDLT4cs4QueryNotesOutOfClosureTest);

end.
