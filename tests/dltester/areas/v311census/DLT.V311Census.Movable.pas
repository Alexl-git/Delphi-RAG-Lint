unit DLT.V311Census.Movable;

/// <summary>2.11 CENSUS311: uses-movable-to-implementation compares places of the index with places of the same text. A unit that was
/// edited after the index was built gives no finding of this rule: its `implementation` line moved, the indexed references did not.</summary>
/// <remarks>Category v311census.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>lint-all on an index that is older than one unit.</summary>
  [TestFixture]
  [Category('v311census')]
  TDLTV311CensusMovableTest = class
  strict private
    FWork: TC4Fx;
    procedure PutUser(const pComment, pInterface: string);
    function Findings: string;
  public
    /// <summary>Makes the work folder.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes it.</summary>
    [TearDown] procedure TearDown;
    /// <summary>A type used in the interface, lines taken out above it since the index was built: no finding.</summary>
    [Test] procedure EditedUnitGivesNoFinding;
    /// <summary>The same edit with the file time of the indexed text: only the text can tell.</summary>
    [Test] procedure EditedInTheSameSecond_NoFinding;
    /// <summary>The same unit written again without a change of its text: judged as before.</summary>
    [Test] procedure TouchedUnitIsStillJudged;
    /// <summary>Positive control: only the implementation uses the type, the index is current.</summary>
    [Test] procedure MovableIsReported;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils;

const
  DB = 'mv.sqlite';
  RULE = 'uses-movable-to-implementation';
  TYPES_UNIT = 'unit MvTypes;'#10'interface'#10'type'#10'  TMvRec = record'#10'    A: Integer;'#10'  end;'#10'implementation'#10'end.'#10;
  USER_UNIT = 'unit MvUser;'#10'interface'#10'uses'#10'  MvTypes;'#10'%s%s'#10'implementation'#10'function Give: Integer;'#10'begin'#10 +
    '  Result := Default(TMvRec).A;'#10'end;'#10'end.'#10;
  COMMENT = '// one'#10'// two'#10'// three'#10'// four'#10;
  IN_INTERFACE = 'procedure Take(const pRec: TMvRec);';
  NOT_IN_INTERFACE = 'procedure Take(pNumber: Integer);';

procedure TDLTV311CensusMovableTest.Setup;
begin
  FWork:= TC4Fx.Create('v311movable');
  FWork.Put('src\MvTypes.pas', TYPES_UNIT);
end;

procedure TDLTV311CensusMovableTest.TearDown;
begin
  FWork.Free;
end;

procedure TDLTV311CensusMovableTest.PutUser(const pComment, pInterface: string);
begin
  FWork.Put('src\MvUser.pas', Format(USER_UNIT, [pComment, pInterface]));
end;

function TDLTV311CensusMovableTest.Findings: string;
begin
  Result:= FWork.Run(['lint-all', '--db', FWork.P(DB), '--library-db', 'none', '--no-reindex']).Out;
end;

procedure TDLTV311CensusMovableTest.EditedUnitGivesNoFinding;
begin
  PutUser(COMMENT, IN_INTERFACE);
  FWork.Index(FWork.P('src'), FWork.P(DB));
  PutUser('', IN_INTERFACE);
  var Text:= Findings;
  Assert.IsFalse(Text.Contains(RULE), Text);
end;

procedure TDLTV311CensusMovableTest.EditedInTheSameSecond_NoFinding;
begin
  PutUser(COMMENT, IN_INTERFACE);
  FWork.Index(FWork.P('src'), FWork.P(DB));
  var Written: TDateTime:= TFile.GetLastWriteTimeUtc(FWork.P('src\MvUser.pas'));
  PutUser('', IN_INTERFACE);
  TFile.SetLastWriteTimeUtc(FWork.P('src\MvUser.pas'), Written);
  var Text:= Findings;
  Assert.IsFalse(Text.Contains(RULE), Text);
end;

procedure TDLTV311CensusMovableTest.TouchedUnitIsStillJudged;
begin
  PutUser(COMMENT, NOT_IN_INTERFACE);
  FWork.Index(FWork.P('src'), FWork.P(DB));
  TFile.SetLastWriteTime(FWork.P('src\MvUser.pas'), Now + 1);
  Assert.Contains(Findings, RULE);
end;

procedure TDLTV311CensusMovableTest.MovableIsReported;
begin
  PutUser(COMMENT, NOT_IN_INTERFACE);
  FWork.Index(FWork.P('src'), FWork.P(DB));
  Assert.Contains(Findings, RULE);
end;

initialization

TDUnitX.RegisterTestFixture(TDLTV311CensusMovableTest);

end.
