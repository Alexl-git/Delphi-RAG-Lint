unit DLT.T5cs4.UnsavedPolicy;

/// <summary>Twin of tests\plugin\run_unsaved_policy.ps1: what the Lint Options page does with unsaved changes (ask while interactive, discard and log at teardown, never a dialog or save from a destructor) -- UnsavedPolicyTests.dpr, linked in-process over src\delphi-plugin\DragLint.Plugin.UnsavedPolicy.pas.</summary>
/// <remarks>12 tests: the 11 checks of UnsavedPolicyTests.dpr. Q1 builds the program as a child with -$Q+ -$R+ like the runner (the in-process checks run without them). Category t5cs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T5cs3.Common;

type
  /// <summary>run_unsaved_policy.ps1 twin.</summary>
  [TestFixture]
  [Category('t5cs4')]
  TDLT5cs4UnsavedPolicyTest = class
  strict private
    FRec: TS3Rec;
  public
    /// <summary>Runs the program's checks once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id (C01 ...).</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T5cs4UnsavedPolicyCheck(const pId: string);
  end;

implementation

uses
  DLT.T2c4.Common,
  DLT.T5cs4.Common,
  System.SysUtils,
  DragLint.Plugin.UnsavedPolicy;

const
  CHECKS = 12;

procedure Check(const AName: string; ACond: Boolean; const ADetail: string = '');
begin
  S3Check(AName + (if ADetail <> '' then ' (' + ADetail + ')' else ''), ACond);
end;

{ ---- UnsavedPolicyTests.dpr declarations, verbatim ---- }
{ What the Lint Options page does with unsaved changes, decided without an IDE.

  WHAT THIS PINS (1.51.2 N5). 1.51.1 asked "Save them now?" from
  TLintOptionsFrame.Destroy. The dock frame is destroyed while the IDE tears
  down, so the question appeared late, and answering Yes ran Save (engine
  spawn + file writes) against IDE services already freed: 5-6 error boxes.
  The rule now: ask only while the page is interactive; at teardown, never
  ask and never save -- discard and log one line. }

/// <summary>UnsavedPolicyTests.dpr main block, verbatim apart from the console output.</summary>
procedure RunProgram;
var
  Dirty, HasData: Boolean;
  NeverAsked    : Boolean;
  Line          : string;
begin
  { 1. nothing to lose -> nothing happens, in either phase }
  Check('1a clean interactive -> nothing',
    DecideUnsaved(False, True, upInteractive) = uaNothing);
  Check('1b clean teardown -> nothing',
    DecideUnsaved(False, True, upTeardown) = uaNothing);
  Check('1c dirty but never loaded, interactive -> nothing',
    DecideUnsaved(True, False, upInteractive) = uaNothing);
  Check('1d dirty but never loaded, teardown -> nothing',
    DecideUnsaved(True, False, upTeardown) = uaNothing);

  { 2. interactive + unsaved -> ask }
  Check('2a dirty interactive -> ask',
    DecideUnsaved(True, True, upInteractive) = uaAsk);

  { 3. teardown + unsaved -> discard, never ask (the N5 regression) }
  Check('3a dirty teardown -> discard',
    DecideUnsaved(True, True, upTeardown) = uaDiscard);
  NeverAsked:= True;
  for Dirty:= False to True do
    for HasData:= False to True do
      if DecideUnsaved(Dirty, HasData, upTeardown) = uaAsk then NeverAsked:= False;
  Check('3b teardown never asks, any input', NeverAsked);

  { 4. interactive never discards silently }
  NeverAsked:= True;
  for Dirty:= False to True do
    for HasData:= False to True do
      if DecideUnsaved(Dirty, HasData, upInteractive) = uaDiscard then NeverAsked:= False;
  Check('4a interactive never discards silently', NeverAsked);

  { 5. the one log line names the page and says the changes were discarded }
  Line:= UnsavedDiscardLogLine('Lint Options');
  Check('5a log line names the page', Line.Contains('Lint Options'));
  Check('5b log line says discarded', Line.Contains('discarded'));
  Check('5c log line is one line', not Line.Contains(#13) and not Line.Contains(#10));
end;

/// <summary>The runner's own build: the program compiled with -$Q+ -$R+ (the BPL's overflow and range checks, which DLTester does not have) must pass 11/0 too.</summary>
procedure RunChecked;
begin
  var Code: Integer;
  var Last: string;
  S4BuildRunChecked('tests\UnsavedPolicyTests.dpr', 't5cs4unsaved', Code, Last);
  Check('Q1 the program built with -$Q+ -$R+ passes (11 checks)', (Code = 0) and SameText(Last, '11 passed, 0 failed'), 'exit ' + IntToStr(Code) + ', ' + Last);
end;
procedure TDLT5cs4UnsavedPolicyTest.SetupFixture;
begin
  FRec:= TS3Rec.Create(CHECKS);
  GS3Rec:= FRec;
  try
    RunProgram;
    RunChecked;
  finally
    GS3Rec:= nil;
  end;
end;

procedure TDLT5cs4UnsavedPolicyTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5cs4UnsavedPolicyTest.T5cs4UnsavedPolicyCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T5cs4UnsavedPolicyCheck', S3Ids(CHECKS));
  TDUnitX.RegisterTestFixture(TDLT5cs4UnsavedPolicyTest);

end.