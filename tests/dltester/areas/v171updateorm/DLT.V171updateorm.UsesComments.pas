unit DLT.V171updateorm.UsesComments;

/// <summary>update-orm cleans a uses clause that holds comments or conditional blocks entry by entry: no comment is lost or
/// moved, a conditional block stays as written, an entry whose comment has no clear owner stays.</summary>
/// <remarks>In-process (OrmRefreshUses). The clauses are the shapes of a real code base, names replaced. Every case compares the
/// whole clause, so a lost comment or a broken comma fails it.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Entry-wise edits of a uses clause with non-code in it.</summary>
  [TestFixture]
  [Category('v171updateorm')]
  TDLV171UpdateOrmUsesComments = class
  public
    /// <summary>Leading commas, `, // 1` above the removed unit: the comment stays as a comment line.</summary>
    [Test] procedure CommentAboveARemovedUnitStaysAsALine;
    /// <summary>Leading commas, a commented-out unit above a kept one: only the unneeded units go.</summary>
    [Test] procedure CommentAboveAKeptUnitStays;
    /// <summary>The last unit goes, the comment line between it and the semicolon stays.</summary>
    [Test] procedure CommentBeforeTheSemicolonStays;
    /// <summary>A comment behind a removed unit on its line becomes a comment line.</summary>
    [Test] procedure CommentBehindARemovedUnitStaysAsALine;
    /// <summary>One comment, a removed and a kept unit on the line: that entry stays and is reported, the rest is cleaned.</summary>
    [Test] procedure SharedCommentLeavesThatEntryOnly;
    /// <summary>Both units of a commented line are removed: the owner is clear, the comment stays alone.</summary>
    [Test] procedure CommentOfTwoRemovedUnitsStays;
    /// <summary>A comment over two lines that touches a removed and a kept unit has no clear owner.</summary>
    [Test] procedure MultiLineCommentBetweenUnitsLeavesTheEntry;
    /// <summary>A conditional block stays byte-identical while a unit behind it goes.</summary>
    [Test] procedure ConditionalBlockStaysUntouched;
    /// <summary>The comma of the unneeded unit belongs to the conditional block: the entry stays.</summary>
    [Test] procedure CommaInsideAConditionalLeavesTheEntry;
    /// <summary>An unneeded unit inside a conditional block is not removed.</summary>
    [Test] procedure UnitInsideAConditionalStays;
    /// <summary>A needed unit is added to a commented clause, in front of a semicolon on its own line.</summary>
    [Test] procedure NeededUnitIsAddedBeforeALoneSemicolon;
    /// <summary>A needed unit is added behind the last unit when the semicolon follows it.</summary>
    [Test] procedure NeededUnitIsAddedBehindTheLastUnit;
    /// <summary>The only unit goes: the clause goes, its comment stays.</summary>
    [Test] procedure OnlyUnitGoesTheCommentStays;
    /// <summary>A comment holding commas, a semicolon and a unit name is no code.</summary>
    [Test] procedure CodeInsideACommentIsNoCode;
  end;

implementation

uses
  System.SysUtils,
  DRagLint.FieldRepo.OrmUses;

const
  CRLF = #13#10;
  HEAD = 'unit uX;' + CRLF + CRLF + 'interface' + CRLF + CRLF;
  TAIL = CRLF + CRLF + 'type TX = class end;' + CRLF + CRLF + 'implementation' + CRLF + CRLF + 'end.' + CRLF;

function Lines(const pLines: array of string): string;
begin
  Result:= string.Join(CRLF, pLines);
end;

{ refreshes a unit with the clause pBefore; pBody is its interface code; checks the clause text and the change lines }
procedure Check(const pBefore, pAfter: array of string; const pChanges: string; const pBody: string = '');
var
  Map: TOrmUnitMap;
  Changes: TArray<string>;
  Text, Body: string;
begin
  Body:= if pBody = '' then TAIL else TAIL.Replace('type TX = class end;', pBody);
  Map:= OrmDefaultUnitMap;
  try
    Text:= OrmRefreshUses(HEAD + Lines(pBefore) + Body,
      function(const pSymbol: string): string
      begin
        Result:= '';
      end, Map, Changes);
  finally
    Map.Free;
  end;
  Assert.AreEqual(HEAD + Lines(pAfter) + Body, Text, False);
  Assert.AreEqual(pChanges, string.Join(' | ', Changes), False);
end;

procedure TDLV171UpdateOrmUsesComments.CommentAboveARemovedUnitStaysAsALine;
begin
  Check(['uses', '  System.Classes', '  , System.SysUtils', '  , Spring .Container.Common', '  , iRuntime', '  , // 1', '      MStreams', '  ;'],
    { v240 ORMGEN24: a unit without statements reaches no string helper, so System.SysUtils goes too (2.3 kept it) }
    ['uses', '  iRuntime', '  // 1', '  ;'],
    'uses -System.Classes | uses -System.SysUtils | uses -Spring.Container.Common | uses -MStreams');
end;

procedure TDLV171UpdateOrmUsesComments.CommentAboveAKeptUnitStays;
begin
  Check(['uses', '  System.Classes', '  , VCL.Graphics', '  , Spring', '  , FireDAC.Stan.Param', '  , MStreams', '  , //MyTypes,', '          iX', '  , uBase', '  ;'],
    ['uses', '  Spring', '  , //MyTypes,', '          iX', '  , uBase', '  ;'],
    'uses -System.Classes | uses -VCL.Graphics | uses -FireDAC.Stan.Param | uses -MStreams');
end;

procedure TDLV171UpdateOrmUsesComments.CommentBeforeTheSemicolonStays;
begin
  Check(['uses', '  CommonExceptions', '  , ExceptionLog7', '  , // call stack unit', '      MyLogging', '  , FIREDAC.Dats', '      // MYTYPES', '  ;'],
    ['uses', '  ExceptionLog7', '  , // call stack unit', '      MyLogging', '      // MYTYPES', '  ;'],
    'uses -CommonExceptions | uses -FIREDAC.Dats');
end;

procedure TDLV171UpdateOrmUsesComments.CommentBehindARemovedUnitStaysAsALine;
begin
  Check(['uses', '  Data.FmtBcd, // numbers', '  MyHand;'], ['uses', '  // numbers', '  MyHand;'], 'uses -Data.FmtBcd');
end;

procedure TDLV171UpdateOrmUsesComments.SharedCommentLeavesThatEntryOnly;
begin
  Check(['uses', '  Data.DB,', '  Data.FmtBcd, MyHand, // both', '  MyOther;'], ['uses', '  Data.FmtBcd, MyHand, // both', '  MyOther;'],
    'uses -Data.DB | uses ?-Data.FmtBcd (kept: a comment on its line may belong to another unit)');
end;

procedure TDLV171UpdateOrmUsesComments.CommentOfTwoRemovedUnitsStays;
begin
  Check(['uses', '  Data.DB, Data.FmtBcd, // both', '  MyHand;'], ['uses', '  // both', '  MyHand;'], 'uses -Data.DB | uses -Data.FmtBcd');
end;

procedure TDLV171UpdateOrmUsesComments.MultiLineCommentBetweenUnitsLeavesTheEntry;
begin
  Check(['uses', '  Data.DB, { one', '  two } MyHand;'], ['uses', '  Data.DB, { one', '  two } MyHand;'],
    'uses ?-Data.DB (kept: a comment on its line may belong to another unit)');
end;

procedure TDLV171UpdateOrmUsesComments.ConditionalBlockStaysUntouched;
begin
  Check(['uses', '  {$IFDEF DEBUG} MyMM, {$ENDIF}', '  Data.FmtBcd,', '  MyHand;'], ['uses', '  {$IFDEF DEBUG} MyMM, {$ENDIF}', '  MyHand;'],
    'uses -Data.FmtBcd');
end;

procedure TDLV171UpdateOrmUsesComments.CommaInsideAConditionalLeavesTheEntry;
begin
  Check(['uses', '  Data.DB,', '  {$IFDEF DEBUG} MyMM, {$ENDIF}', '  Data.FmtBcd;'], ['uses', '  {$IFDEF DEBUG} MyMM, {$ENDIF}', '  Data.FmtBcd;'],
    'uses -Data.DB | uses ?-Data.FmtBcd (kept: part of a conditional block or its comma is)');
end;

procedure TDLV171UpdateOrmUsesComments.UnitInsideAConditionalStays;
begin
  Check(['uses', '  MyHand', '  {$IFDEF DEBUG}', '  , Data.DB', '  {$ENDIF}', '  ;'], ['uses', '  MyHand', '  {$IFDEF DEBUG}', '  , Data.DB', '  {$ENDIF}', '  ;'],
    'uses ?-Data.DB (kept: part of a conditional block or its comma is)');
end;

procedure TDLV171UpdateOrmUsesComments.NeededUnitIsAddedBeforeALoneSemicolon;
begin
  Check(['uses', '  MyHand', '  // last', '  ;'], ['uses', '  MyHand', '  // last', '  , Data.FmtBcd', '  ;'], 'uses +Data.FmtBcd', 'var V: TBcd;');
end;

procedure TDLV171UpdateOrmUsesComments.NeededUnitIsAddedBehindTheLastUnit;
begin
  Check(['uses', '  MyOther, // one', '  MyHand;'], ['uses', '  MyOther, // one', '  MyHand,', '  Data.FmtBcd;'], 'uses +Data.FmtBcd', 'var V: TBcd;');
end;

procedure TDLV171UpdateOrmUsesComments.OnlyUnitGoesTheCommentStays;
begin
  Check(['uses', '  // numbers', '  Data.FmtBcd;'], ['  // numbers'], 'uses -Data.FmtBcd');
end;

procedure TDLV171UpdateOrmUsesComments.CodeInsideACommentIsNoCode;
begin
  Check(['uses', '  // Data.DB, gone; see notes', '  Data.DB,', '  MyHand', '  // ,', '  // MyOld,', ';'],
    ['uses', '  // Data.DB, gone; see notes', '  MyHand', '  // ,', '  // MyOld,', ';'], 'uses -Data.DB');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV171UpdateOrmUsesComments);

end.
