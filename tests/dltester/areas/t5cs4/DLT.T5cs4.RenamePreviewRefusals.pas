unit DLT.T5cs4.RenamePreviewRefusals;

/// <summary>Twin of tests\plugin\run_rename_preview_refusals.ps1: Rename Symbol's Preview enables Apply only when the dry run printed no "refused [" note, and the typeat JSON parse ignores engine banners around the object (RenamePreviewTests.dpr, linked in-process over src\delphi-plugin\DragLint.Plugin.RefactorForm.pas).</summary>
/// <remarks>10 tests: the 10 checks of RenamePreviewTests.dpr (the runner's PASS = the program's checks all pass). Category t5cs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T5cs3.Common;

type
  /// <summary>run_rename_preview_refusals.ps1 twin.</summary>
  [TestFixture]
  [Category('t5cs4')]
  TDLT5cs4RenamePreviewRefusalsTest = class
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
    procedure T5cs4RenamePreviewRefusalsCheck(const pId: string);
  end;

implementation

uses
  DLT.T2c4.Common,
  System.SysUtils,
  DragLint.Plugin.RefactorForm;

const
  CHECKS = 10;
  CLEAN = 'C:\p\A.pas:12:3: R -> RR' + sLineBreak +  // dl:ok hardcoded-absolute-path@d27a -- REVIEWED 2026-12-07 DTEST5C: fixture path, never opened on disk, ported verbatim from the test program the runner builds (tests\*Tests.dpr); kept identical so the twin asserts exactly what the program asserts
          'Dry run: 7 edit(s) across 1 file(s). Pass --apply --project <X.dproj> to write.' + sLineBreak;
  REACH_NOTE = 'drag-lint: note: the index is older than 2 file(s) it covers -- reindex for an exact plan' + sLineBreak + CLEAN;
  REFUSED = 'drag-lint: note: C:\p\B.pas:40:7: refused [shadowed-at-site]: R here is TOther.R' + sLineBreak +
            'drag-lint: note: C:\p\C.pas: refused [binary-dfm]: the form is binary' + sLineBreak + CLEAN;
  TYPEAT = '{"token":"Foo","rename_target":"U.Foo"}';
  BANNER = '(loaded defaults from C:\Projects\.drag-lint.json)';
  TWO_REFUSALS = 2;

procedure Check(const AName: string; ACond: Boolean; const ADetail: string = '');
begin
  S3Check(AName + (if ADetail <> '' then ' (' + ADetail + ')' else ''), ACond);
end;

/// <summary>RenamePreviewTests.dpr main block, verbatim apart from the console output.</summary>
procedure RunProgram;
begin
  var Tok: string;
  var Why: string;
  Check('1a empty output has no refusals', DLRenamePreviewRefusals('') = 0);
  Check('1b a clean dry run has no refusals', DLRenamePreviewRefusals(CLEAN) = 0);
  Check('1c a reach note is not a refusal', DLRenamePreviewRefusals(REACH_NOTE) = 0,
        IntToStr(DLRenamePreviewRefusals(REACH_NOTE)));
  Check('2a positive control: two refusal notes count two', DLRenamePreviewRefusals(REFUSED) = TWO_REFUSALS,
        IntToStr(DLRenamePreviewRefusals(REFUSED)));
  Check('2b LF-only output counts too', DLRenamePreviewRefusals(StringReplace(REFUSED, #13#10, #10, [rfReplaceAll])) = TWO_REFUSALS);
  Check('3a typeat: the bare object resolves', DLParseRenameTarget(TYPEAT, Tok, Why) = 'U.Foo', Tok);
  Check('3b typeat: a banner BEFORE the object is ignored', DLParseRenameTarget(BANNER + TYPEAT, Tok, Why) = 'U.Foo');
  Check('3c typeat: a note AFTER the object is ignored', DLParseRenameTarget(TYPEAT + sLineBreak + BANNER, Tok, Why) = 'U.Foo',
        'token=' + Tok);
  Check('3d typeat: the token comes back with it', Tok = 'Foo', Tok);
  Check('3e typeat: no JSON answers empty', DLParseRenameTarget(BANNER, Tok, Why) = '');
end;

procedure TDLT5cs4RenamePreviewRefusalsTest.SetupFixture;
begin
  FRec:= TS3Rec.Create(CHECKS);
  GS3Rec:= FRec;
  try
    RunProgram;
  finally
    GS3Rec:= nil;
  end;
end;

procedure TDLT5cs4RenamePreviewRefusalsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5cs4RenamePreviewRefusalsTest.T5cs4RenamePreviewRefusalsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T5cs4RenamePreviewRefusalsCheck', S3Ids(CHECKS));
  TDUnitX.RegisterTestFixture(TDLT5cs4RenamePreviewRefusalsTest);

end.
