unit DLT.V290w42.Comments;

/// <summary>2.9 W42: the fix of overwrite-before-read and dead-store-before-out-arg deletes a statement. The comment above goes
/// with it when it speaks of that statement alone; a comment that may speak of more, a marker, a note to do something, a
/// heading and old code stay.</summary>
/// <remarks>RED on the base: the Taken rows, whose comment stayed. The Kept rows are the positive control of the statement: each
/// loses its store. The second pass has text outside ASCII in the comments. Category v290w42.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>One routine of the fixture per case, compared with the expected file after the fix.</summary>
  [TestFixture]
  [Category('v290w42')]
  TDLTV290CommentsTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Indexes the fixture, applies both fixes and records every routine.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure CommentCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Paths;

const
  CASES: array[0..27] of string = (
    'TakenPlain', 'TakenTwoLines', 'TakenBraces', 'TakenOldBraces', 'TakenEach', 'TakenOut',
    'TakenTwo', 'TakenLast', 'KeptOnly', 'KeptNextMarker', 'KeptDoc', 'KeptBlock',
    'KeptOverwriter', 'KeptGap', 'KeptFirst', 'KeptMarker', 'KeptMarkerInGroup', 'KeptOtherMarker',
    'KeptTodo', 'KeptDirective', 'KeptRegion', 'KeptRegionEnd', 'KeptBanner', 'KeptHeading',
    'KeptOldCode', 'KeptTailComment', 'KeptOuter', 'KeptOwnTail');
  RULES: array[0..1] of string = ('overwrite-before-read', 'dead-store-before-out-arg');
  FIXTURE = 'tests\dltester\areas\v290w42\fixture\W42Comments';
  UNIT_FILE = 'W42Comments.pas';
  PLAIN = 'no hit yet';
  FOREIGN = 'noch nichts f'#$00FC'r sp'#$00E4'ter';
  FOREIGN_TAG = 'foreign_';

{ The text of one routine; '' = not there. }
function RoutineText(const pSource, pName: string): string;
begin
  var First: Integer:= pSource.IndexOf('function ' + pName + ':');
  if First < 0 then Exit('');
  Result:= pSource.Substring(First, pSource.IndexOf(#10'end;', First) - First);
end;

{ Runs both fixes over the fixture with one comment text and records each routine. }
procedure RunPass(const pRec: TC4Rec; const pTag, pComment: string);
begin
  var Fx: TC4Fx:= TC4Fx.Create('v290w42');
  try
    var Source: string:= Fx.P(UNIT_FILE);
    var Db: string:= Fx.P('p.sqlite');
    TFile.WriteAllText(Source, TFile.ReadAllText(TDLPaths.Repo(FIXTURE + '.pas')).Replace(PLAIN, pComment), TEncoding.UTF8);
    var Expected: string:= TFile.ReadAllText(TDLPaths.Repo(FIXTURE + '.expected.txt')).Replace(PLAIN, pComment);
    var Log: string:= Fx.Run(['index', Fx.P(''), '--db', Db]).Out;
    for var Rule: string in RULES do
      Log:= Log + Fx.Run(['lint', '--in', Source, '--db', Db, '--rule', Rule, '--fix', '--fix-rule', Rule, '--apply', '--no-backup',
        '--no-compile-gate']).Out;
    var Got: string:= TFile.ReadAllText(Source);
    for var Name: string in CASES do
    begin
      var Want: string:= RoutineText(Expected, Name);
      pRec.Add(pTag + Name, (Want <> '') and (RoutineText(Got, Name) = Want), RoutineText(Got, Name) + #10 + Log);
    end;
    pRec.Add(pTag + 'WholeFile', Got = Expected, Log);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV290CommentsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  RunPass(FRec, '', PLAIN);
  RunPass(FRec, FOREIGN_TAG, FOREIGN);
end;

procedure TDLTV290CommentsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV290CommentsTest.CommentCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

procedure RegisterIds;
begin
  var All: TArray<string>:= [];
  for var Tag: string in TArray<string>.Create('', FOREIGN_TAG) do
  begin
    for var Name: string in CASES do All:= All + [Tag + Name];
    All:= All + [Tag + 'WholeFile'];
  end;
  TC4Registry.Add('CommentCheck', All);
end;

initialization
  RegisterIds;
  TDUnitX.RegisterTestFixture(TDLTV290CommentsTest);

end.