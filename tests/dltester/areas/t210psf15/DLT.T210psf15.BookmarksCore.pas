unit DLT.T210psf15.BookmarksCore;

/// <summary>Twin of tests\plugin\run_bookmarks_core.ps1 (BookmarksCoreTests.dpr, linked in-process over src\delphi-plugin\DragLint.Plugin.BookmarksCore.pas).</summary>
/// <remarks>20 tests = the program's 20 checks. Pure command-line / JSON-parse / path code, no process spawned. Category t210psf15.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T5cs3.Common;

type
  /// <summary>run_bookmarks_core.ps1 twin.</summary>
  [TestFixture]
  [Category('t210psf15')]
  TDLT210psf15BookmarksCoreTest = class
  strict private
    FRec: TS3Rec;
  public
    /// <summary>Runs the ported program once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check of the program.</summary>
    /// <param name="pId">Check id (C01 ...).</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T210psf15BookmarksCoreCheck(const pId: string);
  end;

implementation

uses
  DLT.T2c4.Common,
  System.SysUtils,
  System.DateUtils,
  DragLint.Plugin.BookmarksCore;

const
  CHECKS = 20;

const
  STDERR_LINE = '(loaded defaults from C:\Projects\.drag-lint.json)' + sLineBreak;
  LIST_JSON = '[{"file":"C:\\s\\bk.pas","line":6,"kind":"user","code":"1","hash":"","reason":""},' +
              '{"file":"C:\\s\\bk.pas","line":7,"kind":"user","code":"2","hash":"","reason":""},' +
              '{"file":"C:\\s\\bk.pas","line":8,"kind":"dl","code":"ABC123","hash":"","reason":"tagged"}]';
  STRIP_JSON = '{"verb":"bookmarks-strip","apply":false,"sidecar":"","files":1,"count":3,"bookmarks":[' +
               '{"file":"C:\\s\\bk.pas","line":6,"kind":"user","code":"1","hash":"","reason":"","mode":"line"},' +
               '{"file":"C:\\s\\bk.pas","line":7,"kind":"user","code":"2","hash":"","reason":"","mode":"trailing"},' +
               '{"file":"C:\\s\\bk.pas","line":8,"kind":"dl","code":"ABC123","hash":"","reason":"tagged","mode":"trailing"}]}';
  RESTORE_JSON = '{"verb":"bookmarks-restore","apply":true,"sidecar":"C:\\x.json","restored":2,"already":0,"unplaced":1,"bookmarks":[' +
                 '{"file":"C:\\s\\bk.pas","line":6,"kind":"user","code":"1","mode":"line","status":"restored"},' +
                 '{"file":"C:\\s\\BK.pas","line":7,"kind":"user","code":"2","mode":"trailing","status":"restored"},' +
                 '{"file":"C:\\s\\other.pas","line":0,"kind":"dl","code":"ABC123","mode":"trailing","status":"unplaced"}]}';
  ERROR_TEXT = 'ERROR: bookmarks-strip: path not found: C:\nope.pas' + sLineBreak;

procedure Check(const AName: string; ACond: Boolean; const ADetail: string = '');
begin
  S3Check(AName + (if ACond then '' else ' ' + ADetail), ACond);
end;

/// <summary>The main block of BookmarksCoreTests.dpr.</summary>
procedure RunProgram;
var
  Rows: TArray<TBookmarkRow>;
  C   : TBookmarkVerbCounts;
  S   : string;
begin
  S:= BookmarksListCmdLine('C:\e\drag-lint.exe', 'C:\s\bk.pas', '');
  Check('1a list command', S = '"C:\e\drag-lint.exe" bookmarks --in "C:\s\bk.pas" --json', S);
  S:= BookmarksListCmdLine('e.exe', 'u.pas', '3');
  Check('1b find by code', S = '"e.exe" bookmarks --in "u.pas" --name "3" --json', S);
  S:= BookmarksStripCmdLine('e.exe', 'u.pas', 'C:\side.json', False);
  Check('1c strip dry run uses --output and no --apply', S = '"e.exe" bookmarks-strip --in "u.pas" --output "C:\side.json" --json', S);
  S:= BookmarksStripCmdLine('e.exe', 'u.pas', 'C:\side.json', True);
  Check('1d strip apply', S = '"e.exe" bookmarks-strip --in "u.pas" --output "C:\side.json" --apply --json', S);
  S:= BookmarksRestoreCmdLine('e.exe', 'C:\side.json', True);
  Check('1e restore apply', S = '"e.exe" bookmarks-restore --from "C:\side.json" --apply --json', S);

  Check('2a list answer parses past the stderr line', ParseBookmarkRows(STDERR_LINE + LIST_JSON, Rows));
  Check('2b three rows', Length(Rows) = 3, IntToStr(Length(Rows)));
  if Length(Rows) = 3 then
  begin
    Check('2c row fields', (Rows[1].Line = 7) and (Rows[1].Code = '2') and (Rows[1].FilePath = 'C:\s\bk.pas'));
    Check('2d tagged row', (Rows[2].Kind = 'dl') and (Rows[2].Reason = 'tagged'));
    Check('2e pick text, user', BookmarkRowText(Rows[0]) = 'bk1  line 6', BookmarkRowText(Rows[0]));
    Check('2f pick text, tagged', BookmarkRowText(Rows[2]) = 'bk:ABC123  line 8  -- tagged', BookmarkRowText(Rows[2]));
  end;
  Check('2g positive control: an error text is not a list', not ParseBookmarkRows(ERROR_TEXT, Rows) and (Length(Rows) = 0));
  Check('2h an empty array is a list with no rows', ParseBookmarkRows('[]', Rows) and (Length(Rows) = 0));

  Check('3a strip answer parses', ParseBookmarkVerbCounts(STDERR_LINE + STRIP_JSON, C));
  Check('3b strip count', (C.Count = 3) and (Length(C.Files) = 1), Format('count %d files %d', [C.Count, Length(C.Files)]));
  Check('3c restore answer parses', ParseBookmarkVerbCounts(RESTORE_JSON + sLineBreak + STDERR_LINE, C));
  Check('3d restore counts', (C.Restored = 2) and (C.Unplaced = 1) and (C.Already = 0),
        Format('restored %d unplaced %d already %d', [C.Restored, C.Unplaced, C.Already]));
  Check('3e files are distinct, case-insensitively', Length(C.Files) = 2, IntToStr(Length(C.Files)));
  Check('3f positive control: an error text has no counts', not ParseBookmarkVerbCounts(ERROR_TEXT, C) and (C.Count = 0));

  S:= BookmarkSidecarPath('C:\Users\u\AppData\Local', 'C:\src\Main.pas', EncodeDate(2026, 11, 8) + EncodeTime(9, 5, 7, 0));
  Check('4a sidecar path is per user, stamped', S = 'C:\Users\u\AppData\Local\drag-lint\bookmarks\Main-20261108-090507.json', S);

end;

procedure TDLT210psf15BookmarksCoreTest.SetupFixture;
begin
  FRec:= TS3Rec.Create(CHECKS);
  GS3Rec:= FRec;
  try
    RunProgram;
  finally
    GS3Rec:= nil;
  end;
end;

procedure TDLT210psf15BookmarksCoreTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT210psf15BookmarksCoreTest.T210psf15BookmarksCoreCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T210psf15BookmarksCoreCheck', S3Ids(CHECKS));
  TDUnitX.RegisterTestFixture(TDLT210psf15BookmarksCoreTest);

end.