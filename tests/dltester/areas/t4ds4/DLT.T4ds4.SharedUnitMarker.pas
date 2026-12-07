unit DLT.T4ds4.SharedUnitMarker;

/// <summary>Twin of run_shared_unit_marker.ps1: the dl:shared unit marker and `shared-unit --in <file> [--add-project P] [--apply] --json`: the reader is a comment-state scanner (marker found below a line-1 block comment, inside a block comment without the closing brace, never in a string literal, never below the interface line, never as comment PROSE or after a second //); the writer is dry-run by default, idempotent, appends in written order, keeps CRLF and 7-bit ASCII, puts a new marker on the unit line (leading an existing comment) and fails non-zero on a missing file or missing --in.</summary>
/// <remarks>36 runner checks -> 36 tests, 1:1 (ids = the runner Check names). The 14 fixture units are written in Delphi; every engine call is a spawned engine (stdout only, as 2&gt;$null); the writing checks run in the runner order on the same scratch files. Category t4ds4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_shared_unit_marker.ps1 twin.</summary>
  [TestFixture]
  [Category('t4ds4')]
  TDLT4ds4SharedUnitMarkerTest = class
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
    procedure T1MarkerCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Process,
  DLT.T3s1.Common,
  DLT.T4ds4.Common;

const
  IDS: array[0..35] of string = (
    'unmarked unit is not shared',
    'marked unit is shared',
    'projects parse in written order',
    'marker is found below a line-1 block comment',
    'projects parse below a line-1 block comment',
    'a marker inside a block comment is a marker',
    'the closing brace is not a project name',
    'dl:shared in a string literal is not a marker',
    'a marker below the interface line is out of scope',
    'D26: dl:shared in header brace-comment PROSE is not a marker',
    'D26: dl:shared mid-way through a line comment is not a marker',
    'D26: dl:shared in star-paren comment prose is not a marker',
    'D26: dl:shared after a second // in a line comment is not a marker',
    'D26: // note: // dl:shared prose above the unit line is not a marker',
    'D26: the pre-D26 writer shape (// note // dl:shared A) reads as NOT shared',
    'adding a listed project reports was_added:false',
    'adding a listed project is a no-op',
    'dry-run does not write',
    'dry-run still reports what it would produce',
    'dry-run reports applied:false',
    'apply writes the new project',
    'apply appends in written order',
    'apply preserves the unit declaration',
    'apply keeps the file CRLF',
    'apply keeps the file 7-bit ASCII',
    'a second apply of the same project is a no-op',
    'an unmarked unit gets a marker',
    'the new marker lands on the unit line',
    'appending inside a block comment keeps the terminator',
    'the appended project parses back',
    'D26: a marker added to a unit line that already has a comment parses back',
    'D26: ...and the file now reads as shared',
    'D26: ...the marker LEADS the existing comment, whose text is preserved',
    'D26: a second project lands before the note and parses back',
    'a missing file is a non-zero exit, not a crash',
    'a missing --in prints usage and exits non-zero');

/// <summary>The runner's Invoke-SharedUnit: one spawned `shared-unit` run, stdout parsed as JSON; nil when unparseable (the caller frees it).</summary>
function Run(pFx: TC4Fx; const pPath, pAdd: string; pApply: Boolean): TJSONValue;  // dl:ok boolean-flag-parameter@efc6 -- REVIEWED 2026-12-06 DTEST4D: mirrors the runner Invoke-SharedUnit -Apply switch; every check passes it literally
begin
  var A: TArray<string>:= ['shared-unit', '--in', pPath, '--json'];
  if pAdd <> '' then
    A:= A + ['--add-project', pAdd];
  if pApply then
    A:= A + ['--apply'];
  var Txt: string:= Trim(TT3.Go(pFx, A).StdOut);
  Result:= TJSONObject.ParseJSONValue(Txt);
end;

/// <summary>`$r.is_shared` as a truth value: a missing r or member reads false.</summary>
function Shared(pJ: TJSONValue): Boolean;
begin
  Result:= (pJ <> nil) and (pJ.FindValue('is_shared') is TJSONBool) and TJSONBool(pJ.FindValue('is_shared')).AsBoolean;
end;

/// <summary>`$r.projects -join ','`.</summary>
function Projs(pJ: TJSONValue): string;
begin
  Result:= '';
  var A: TJSONValue:= (if pJ = nil then nil else pJ.FindValue('projects'));
  if A is TJSONArray then
    for var V: TJSONValue in TJSONArray(A) do
      Result:= Result + (if Result = '' then '' else ',') + V.Value;
end;

/// <summary>`$r.&lt;pKey&gt; -eq $true / $false` (False for a missing member).</summary>
function Flag(pJ: TJSONValue; const pKey: string; pWant: Boolean): Boolean;
begin
  var V: TJSONValue:= (if pJ = nil then nil else pJ.FindValue(pKey));
  Result:= (V is TJSONBool) and (TJSONBool(V).AsBoolean = pWant);
end;

/// <summary>Writes a fixture unit under its name and returns the path.</summary>
function MakeUnit(pFx: TC4Fx; const pName, pText: string): string;
begin
  Result:= pFx.P(pName + '.pas');
  TT4s4.Put(Result, pText);
end;

procedure TDLT4ds4SharedUnitMarkerTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4ds4sharedmarker');
  try
    var Plain: string:= MakeUnit(Fx, 'PlainUnit', 'unit PlainUnit;'#10'interface'#10'implementation'#10'end.'#10);
    var Marked: string:= MakeUnit(Fx, 'MarkedUnit', 'unit MarkedUnit;   // dl:shared YADF'#10'interface'#10'implementation'#10'end.'#10);
    var Two: string:= MakeUnit(Fx, 'TwoProjectUnit', 'unit TwoProjectUnit;   // dl:shared YADF, YADFOT'#10'interface'#10'implementation'#10'end.'#10);
    var BlockFirst: string:= MakeUnit(Fx, 'BlockCommentUnit', '{'#10'  This is a header block comment.'#10'  It occupies line 1, which is the whole point of this fixture.'#10'}'#10 +
      'unit BlockCommentUnit;   // dl:shared ProjectA, ProjectB'#10'interface'#10'implementation'#10'end.'#10);
    var InBlock: string:= MakeUnit(Fx, 'InBlockUnit', 'unit InBlockUnit;'#10'{ dl:shared Alpha, Beta }'#10'interface'#10'implementation'#10'end.'#10);
    var Literal: string:= MakeUnit(Fx, 'LiteralUnit', 'unit LiteralUnit;'#10'interface'#10'const'#10'  MARK = ''dl:shared NotAProject'';'#10'implementation'#10'end.'#10);
    var Late: string:= MakeUnit(Fx, 'LateMarkerUnit', 'unit LateMarkerUnit;'#10'interface'#10'implementation'#10'// dl:shared TooLate'#10'end.'#10);
    var Prose: string:= MakeUnit(Fx, 'ProseUnit', 'unit ProseUnit;'#10'{ Facts about shared units. When the unit is marked `dl:shared`, the entry'#10 +
      '  names a unit outside this closure, and the staleness rule applies. }'#10'interface'#10'implementation'#10'end.'#10);
    var ProseLine: string:= MakeUnit(Fx, 'ProseLineUnit', 'unit ProseLineUnit;   // see dl:shared below'#10'interface'#10'implementation'#10'end.'#10);
    var ProseParen: string:= MakeUnit(Fx, 'ProseParenUnit', '(* The dl:shared marker is described here, not declared. *)'#10'unit ProseParenUnit;'#10'interface'#10'implementation'#10'end.'#10);
    var ReArm1: string:= MakeUnit(Fx, 'ReArm1', 'unit ReArm1;   // see // dl:shared below'#10'interface'#10'implementation'#10'end.'#10);
    var ReArm2: string:= MakeUnit(Fx, 'ReArm2', '// note: // dl:shared is explained in the wiki'#10'unit ReArm2;'#10'interface'#10'implementation'#10'end.'#10);
    var OldShape: string:= MakeUnit(Fx, 'OldShapeUnit', 'unit OldShapeUnit;   // keep in sync // dl:shared YADF'#10'interface'#10'implementation'#10'end.'#10);
    var Trailing: string:= MakeUnit(Fx, 'TrailingCommentUnit', 'unit TrailingCommentUnit;   // keep in sync with the server copy'#10'interface'#10'implementation'#10'end.'#10);
    var Keep: TArray<TJSONValue>:= nil;
    try
      // reading
      var R: TJSONValue:= Run(Fx, Plain, '', False);
      Keep:= Keep + [R];
      FRec.Add(IDS[0], (R <> nil) and not Shared(R), '');
      R:= Run(Fx, Marked, '', False);
      Keep:= Keep + [R];
      FRec.Add(IDS[1], Shared(R), '');
      R:= Run(Fx, Two, '', False);
      Keep:= Keep + [R];
      FRec.Add(IDS[2], Projs(R) = 'YADF,YADFOT', 'got ''' + Projs(R) + '''');
      R:= Run(Fx, BlockFirst, '', False);
      Keep:= Keep + [R];
      FRec.Add(IDS[3], Shared(R), 'line 1 here is the { of a header comment');
      FRec.Add(IDS[4], Projs(R) = 'ProjectA,ProjectB', 'got ''' + Projs(R) + '''');
      R:= Run(Fx, InBlock, '', False);
      Keep:= Keep + [R];
      FRec.Add(IDS[5], Shared(R), '');
      FRec.Add(IDS[6], Projs(R) = 'Alpha,Beta', 'got ''' + Projs(R) + '''');
      R:= Run(Fx, Literal, '', False);
      Keep:= Keep + [R];
      FRec.Add(IDS[7], not Shared(R), 'the reader tracks comment/string state instead of matching text');
      R:= Run(Fx, Late, '', False);
      Keep:= Keep + [R];
      FRec.Add(IDS[8], not Shared(R), 'the marker is a unit-level declaration, not a statement');
      var Prose14: TArray<string>:= [Prose, ProseLine, ProseParen, ReArm1, ReArm2, OldShape];
      for var I: Integer:= 0 to High(Prose14) do
      begin
        R:= Run(Fx, Prose14[I], '', False);
        Keep:= Keep + [R];
        FRec.Add(IDS[9 + I], (R <> nil) and not Shared(R), 'got is_shared=' + BoolToStr(Shared(R), True) + ' projects=''' + Projs(R) + '''');
      end;
      // writing
      var Before: string:= TFile.ReadAllText(Two, TEncoding.ASCII);
      R:= Run(Fx, Two, 'YADF', True);
      Keep:= Keep + [R];
      var After: string:= TFile.ReadAllText(Two, TEncoding.ASCII);
      FRec.Add(IDS[15], Flag(R, 'was_added', False), '');
      FRec.Add(IDS[16], Before = After, 'idempotent: the menu item will be pressed twice');
      Before:= TFile.ReadAllText(Marked, TEncoding.ASCII);
      R:= Run(Fx, Marked, 'YADFOT', False);
      Keep:= Keep + [R];
      After:= TFile.ReadAllText(Marked, TEncoding.ASCII);
      FRec.Add(IDS[17], Before = After, 'default is dry-run, matching allow');
      FRec.Add(IDS[18], Projs(R) = 'YADF,YADFOT', 'got ''' + Projs(R) + '''');
      FRec.Add(IDS[19], Flag(R, 'applied', False), '');
      R:= Run(Fx, Marked, 'YADFOT', True);
      Keep:= Keep + [R];
      After:= TFile.ReadAllText(Marked, TEncoding.ASCII);
      FRec.Add(IDS[20], Flag(R, 'was_added', True) and Flag(R, 'applied', True), '');
      FRec.Add(IDS[21], Projs(R) = 'YADF,YADFOT', 'got ''' + Projs(R) + '''');
      FRec.Add(IDS[22], After.Contains('unit MarkedUnit;'), 'only the marker may change');
      var Lf: Integer:= After.Length - After.Replace(#10, '').Length;
      var Crlf: Integer:= After.Length - After.Replace(#13#10, '').Length;
      FRec.Add(IDS[23], Lf * 2 = Crlf, 'these sources are strict CRLF');
      FRec.Add(IDS[24], not TT4s4.HasNonAscii(After), '');
      R:= Run(Fx, Marked, 'YADFOT', True);
      Keep:= Keep + [R];
      FRec.Add(IDS[25], Flag(R, 'was_added', False), 'idempotent at the file level, not just the report');
      R:= Run(Fx, Plain, 'YADF', True);
      Keep:= Keep + [R];
      After:= TFile.ReadAllText(Plain, TEncoding.ASCII);
      FRec.Add(IDS[26], Flag(R, 'was_added', True) and Shared(R), '');
      FRec.Add(IDS[27], TT4s4.RxM(After, '^unit PlainUnit;\s+// dl:shared YADF\s*$'), 'first line is now: ' + After.Split([#13#10])[0]);
      R:= Run(Fx, InBlock, 'Gamma', True);
      Keep:= Keep + [R];
      After:= TFile.ReadAllText(InBlock, TEncoding.ASCII);
      FRec.Add(IDS[28], After.Contains('{ dl:shared Alpha, Beta, Gamma }'), 'marker line is: ' + After);
      FRec.Add(IDS[29], Projs(R) = 'Alpha,Beta,Gamma', 'got ''' + Projs(R) + '''');
      R:= Run(Fx, Trailing, 'YADF', True);
      Keep:= Keep + [R];
      After:= TFile.ReadAllText(Trailing, TEncoding.ASCII);
      var First: string:= After.Split([#13#10])[0];
      FRec.Add(IDS[30], Flag(R, 'was_added', True) and Flag(R, 'applied', True) and (Projs(R) = 'YADF'), 'got projects=''' + Projs(R) + '''');
      var R2: TJSONValue:= Run(Fx, Trailing, '', False);
      Keep:= Keep + [R2];
      FRec.Add(IDS[31], Shared(R2), 'first line is now: ' + First);
      FRec.Add(IDS[32], First = 'unit TrailingCommentUnit;   // dl:shared YADF // keep in sync with the server copy', 'first line is now: ' + First);
      R:= Run(Fx, Trailing, 'YADFOT', True);
      Keep:= Keep + [R];
      First:= TFile.ReadAllText(Trailing, TEncoding.ASCII).Split([#13#10])[0];
      FRec.Add(IDS[33], (Projs(R) = 'YADF,YADFOT') and (First = 'unit TrailingCommentUnit;   // dl:shared YADF, YADFOT // keep in sync with the server copy'), 'first line is now: ' + First);
      // errors
      var Miss: TDLProcResult:= TT3.Go(Fx, ['shared-unit', '--in', Fx.P('NoSuchUnit.pas'), '--json']);
      FRec.Add(IDS[34], Miss.ExitCode <> 0, 'exit=' + IntToStr(Miss.ExitCode));
      var NoIn: TDLProcResult:= TT3.Go(Fx, ['shared-unit', '--json']);
      FRec.Add(IDS[35], NoIn.ExitCode <> 0, 'exit=' + IntToStr(NoIn.ExitCode));
    finally
      for var K: TJSONValue in Keep do
        K.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4ds4SharedUnitMarkerTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4ds4SharedUnitMarkerTest.T1MarkerCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1MarkerCheck', IDS);
  TDUnitX.RegisterTestFixture(TDLT4ds4SharedUnitMarkerTest);

end.
