unit DLT.V171updateorm.Preserve;

/// <summary>verify-preserve: a uses clause the run adds, removes or cleans is the verb's own work and no outside change; every
/// other difference, a comment of the clause included, still is.</summary>
/// <remarks>In-process (VerifyPreserve).</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>The uses clause in the comparison of verify-preserve.</summary>
  [TestFixture]
  [Category('v171updateorm')]
  TDLV171UpdateOrmPreserve = class
  public
    /// <summary>A clause added to a section that had none counts as 0 changes; its units are listed.</summary>
    [Test] procedure AddedClauseIsNoOutsideChange;
    /// <summary>A clause removed as a whole counts as 0 changes.</summary>
    [Test] procedure RemovedClauseIsNoOutsideChange;
    /// <summary>A cleaned clause that keeps its comment counts as 0 changes.</summary>
    [Test] procedure CleanedClauseWithItsCommentIsNoOutsideChange;
    /// <summary>The only unit of a clause removed, its comment kept: 0 changes.</summary>
    [Test] procedure CommentLeftOfARemovedClauseIsNoOutsideChange;
    /// <summary>Control: hand code lost next to an added clause counts.</summary>
    [Test] procedure ControlLossBesideAnAddedClauseCounts;
    /// <summary>Control: a comment of the clause that is gone counts.</summary>
    [Test] procedure ControlLostCommentOfTheClauseCounts;
    /// <summary>Control: code behind the semicolon of the clause that is gone counts.</summary>
    [Test] procedure ControlLossBehindTheSemicolonCounts;
    /// <summary>Control: a blank line lost elsewhere in the unit counts.</summary>
    [Test] procedure ControlBlankLineElsewhereCounts;
  end;

implementation

uses
  System.SysUtils,
  DRagLint.FieldRepo.OrmPreserve;

const
  CRLF = #13#10;
  HEAD = 'unit uX;' + CRLF + CRLF + 'interface' + CRLF + CRLF;
  MIDDLE = 'type TX = class end;' + CRLF + CRLF + 'implementation' + CRLF + CRLF;
  TAIL = 'const HAND = 1;' + CRLF + CRLF + 'end.' + CRLF;

function Changed(const pBefore, pAfter: string; out pResult: TOrmPreserveResult): Integer;
var
  Input: TOrmPreserveInput;
begin
  Input.Name:= 'uX';
  Input.Before:= pBefore;
  Input.After:= pAfter;
  Input.HasBefore:= True;
  Input.HasAfter:= True;
  pResult:= VerifyPreserve([Input])[0];
  Result:= pResult.OutsideChanged;
end;

procedure TDLV171UpdateOrmPreserve.AddedClauseIsNoOutsideChange;
var
  R: TOrmPreserveResult;
  N: Integer;
begin
  N:= Changed(HEAD + MIDDLE + TAIL, HEAD + MIDDLE + 'uses' + CRLF + '  MyNew;' + CRLF + CRLF + TAIL, R);
  Assert.AreEqual(0, N, string.Join('|', R.Samples));
  Assert.AreEqual('MyNew', string.Join(',', R.UsesAdded));
end;

procedure TDLV171UpdateOrmPreserve.RemovedClauseIsNoOutsideChange;
var
  R: TOrmPreserveResult;
  N: Integer;
begin
  N:= Changed(HEAD + 'uses' + CRLF + '  MyOld;' + CRLF + CRLF + MIDDLE + TAIL, HEAD + CRLF + MIDDLE + TAIL, R);
  Assert.AreEqual(0, N, string.Join('|', R.Samples));
  Assert.AreEqual('MyOld', string.Join(',', R.UsesRemoved));
end;

procedure TDLV171UpdateOrmPreserve.CleanedClauseWithItsCommentIsNoOutsideChange;
var
  R: TOrmPreserveResult;
  N: Integer;
begin
  N:= Changed(HEAD + 'uses' + CRLF + '  A' + CRLF + '  , // one; two' + CRLF + '    B' + CRLF + '  ;' + CRLF + MIDDLE + TAIL,
    HEAD + 'uses' + CRLF + '  A' + CRLF + '  // one; two' + CRLF + '  ;' + CRLF + MIDDLE + TAIL, R);
  Assert.AreEqual(0, N, string.Join('|', R.Samples));
  Assert.AreEqual('B', string.Join(',', R.UsesRemoved));
end;

procedure TDLV171UpdateOrmPreserve.CommentLeftOfARemovedClauseIsNoOutsideChange;
var
  R: TOrmPreserveResult;
  N: Integer;
begin
  N:= Changed(HEAD + 'uses' + CRLF + '  // one' + CRLF + '  A;' + CRLF + CRLF + MIDDLE + TAIL,
    HEAD + '  // one' + CRLF + CRLF + MIDDLE + TAIL, R);
  Assert.AreEqual(0, N, string.Join('|', R.Samples));
end;

procedure TDLV171UpdateOrmPreserve.ControlLossBesideAnAddedClauseCounts;
var
  R: TOrmPreserveResult;
begin
  Assert.AreEqual(1, Changed(HEAD + MIDDLE + '// hand' + CRLF + TAIL, HEAD + MIDDLE + 'uses' + CRLF + '  MyNew;' + CRLF + CRLF + TAIL, R));
end;

procedure TDLV171UpdateOrmPreserve.ControlLostCommentOfTheClauseCounts;
var
  R: TOrmPreserveResult;
begin
  Assert.AreEqual(1, Changed(HEAD + 'uses' + CRLF + '  A, // one' + CRLF + '  B;' + CRLF + MIDDLE + TAIL,
    HEAD + 'uses' + CRLF + '  B;' + CRLF + MIDDLE + TAIL, R));
end;

procedure TDLV171UpdateOrmPreserve.ControlLossBehindTheSemicolonCounts;
var
  R: TOrmPreserveResult;
begin
  Assert.AreEqual(1, Changed(HEAD + 'uses A; {$M+}' + CRLF + MIDDLE + TAIL, HEAD + 'uses A;' + CRLF + MIDDLE + TAIL, R));
end;

procedure TDLV171UpdateOrmPreserve.ControlBlankLineElsewhereCounts;
var
  R: TOrmPreserveResult;
begin
  Assert.AreEqual(1, Changed(HEAD + MIDDLE + TAIL, HEAD + MIDDLE + 'uses' + CRLF + '  MyNew;' + CRLF + CRLF + TAIL.Replace('1;' + CRLF + CRLF, '1;' + CRLF), R));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV171UpdateOrmPreserve);

end.
