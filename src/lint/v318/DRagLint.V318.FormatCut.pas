unit DRagLint.V318.FormatCut;

{ Rule format-specifier-invalid: a % in a format text that begins no conversion. Tried in Delphi 13, Win32 and Win64, with every character
  of the basic plane behind the %:
    a letter or a number that is no type (%q, %i, 100%der with a text)   raises EConvertError
    any other character (a blank, a comma, a line break, a quote)        ends the result there, without an error: '100% of %s' gives '100'
    the end of the text                                                  drops the % and what follows it, without an error
  Index, minus, width and precision may stand before the character: '%5 s' and '%0:%' cut as well. Until 2.18 the check was in
  TAstChecker.CheckFormatCall and read one plain literal only. }

interface

uses
  DRagLint.Core.Model
  , DRagLint.V210.BugShape.Support
  ;

const
  /// <summary>Rule id: a % in a format text that Format rejects or where it ends the text.</summary>
  RULE_FORMAT_SPECIFIER_INVALID = 'format-specifier-invalid';

/// <summary>Finds Format calls whose text has a % that begins no conversion.</summary>
/// <param name="AUnit">The parsed unit.</param>
/// <returns>One finding per call, on the format text, for the first such %. The message says whether Format raises or cuts the text.</returns>
/// <remarks>Read are Format and WideFormat (also with SysUtils in front), string.Format, FmtStr, CreateFmt, CreateFmtHelp and AppendFormat. The text is a
/// literal, a named constant or a resourcestring, or several of them joined by +. A constant needs an index. Silent for every other text, and for a
/// name that a variable or parameter hides.</remarks>
function CheckFormatCut(AUnit: TBugShapeUnit): TArray<TLintFinding>;

implementation

uses
  System.Character
  , System.StrUtils
  , System.SysUtils
  , TreeSitter
  , DRagLint.V151.CMP.Support
  , DRagLint.V270.ConstValue
  ;

const
  { the format text is the first argument }
  FORMAT_NAMES: array[0..6] of string = ('format', 'sysutils.format', 'system.sysutils.format', 'string.format', 'wideformat',
    'sysutils.wideformat', 'system.sysutils.wideformat');
  { it is the second one }
  FMTSTR_NAMES: array[0..2] of string = ('fmtstr', 'sysutils.fmtstr', 'system.sysutils.fmtstr');
  { methods, behind any receiver }
  FORMAT_METHODS: array[0..2] of string = ('createfmt', 'createfmthelp', 'appendformat');
  SIGN    = '%';
  TYPES   = ['d', 'D', 'u', 'U', 'e', 'E', 'f', 'F', 'g', 'G', 'n', 'N', 'm', 'M', 'p', 'P', 's', 'S', 'x', 'X'];
  DIGITS  = ['0'..'9'];
  IS_TEXT = 's:'; { how TConstReader marks a text }
  ADVICE  = ' Write %% for a percent sign.';

type
  { ffAtEnd: the text ends before the conversion has its type }
  TFormatFault = (ffNone, ffRaises, ffCuts, ffAtEnd);

{ The first % that begins no conversion. APiece: from the % to the character that is no type. }
function FirstFault(const AText: string; out APiece: string): TFormatFault;

  function SkipNumber(AFrom: Integer): Integer;
  begin
    Result:= AFrom;
    if (Result <= Length(AText)) and (AText[Result] = '*') then Exit(Result + 1);
    while (Result <= Length(AText)) and CharInSet(AText[Result], DIGITS) do Inc(Result);
  end;

  { Behind [index:][-][width][.precision]; '%:s' has index 0, '%.d' has precision 0. }
  function TypeAt(ASign: Integer): Integer;
  begin
    Result:= ASign + 1;
    while (Result <= Length(AText)) and CharInSet(AText[Result], DIGITS) do Inc(Result);
    if (Result <= Length(AText)) and (AText[Result] = ':') then Inc(Result) else Result:= ASign + 1;
    if (Result <= Length(AText)) and (AText[Result] = '-') then Inc(Result);
    Result:= SkipNumber(Result);
    if (Result <= Length(AText)) and (AText[Result] = '.') then Result:= SkipNumber(Result + 1);
  end;

begin
  APiece:= '';
  var LSign: Integer:= Pos(SIGN, AText);
  while LSign > 0 do
  begin
    var LEnd: Integer:= LSign + 1;
    if Copy(AText, LEnd, 1) <> SIGN then
    begin
      LEnd:= TypeAt(LSign);
      APiece:= Copy(AText, LSign, LEnd - LSign + 1);
      if LEnd > Length(AText) then Exit(ffAtEnd);
      if AText[LEnd].IsLetter or AText[LEnd].IsNumber then
      begin
        if not CharInSet(AText[LEnd], TYPES) then Exit(ffRaises);
      end
      else Exit(ffCuts);
    end;
    LSign:= Pos(SIGN, AText, LEnd + 1);
  end;
  Result:= ffNone;
end;

{ The argument that holds the format text; a null node when the call is none of these. }
function FormatArgument(AUnit: TBugShapeUnit; const ACall: TTSNode): TTSNode;
begin
  Result:= Default(TTSNode);
  var LEntity: TTSNode:= ACall.ChildByField('entity');
  var LName: string:= AUnit.Key(LEntity);
  var LIndex: Integer:= 0;
  if MatchStr(LName, FMTSTR_NAMES) then LIndex:= 1
  else if not MatchStr(LName, FORMAT_NAMES) and ((LEntity.NodeType <> 'exprDot') or not MatchStr(CmpLeaf(LName), FORMAT_METHODS)) then Exit;
  if TBugShapeUnit.ArgCount(ACall) > LIndex + 1 then Result:= TBugShapeUnit.Arg(ACall, LIndex);
end;

{ Only literals and names that are constants here, joined by +? }
function IsConstantText(AUnit: TBugShapeUnit; const ANode: TTSNode): Boolean;
begin
  var LNode: TTSNode:= TBugShapeUnit.Strip(ANode);
  if LNode.IsNull then Exit(False);
  if LNode.NodeType = 'exprBinary' then
    Exit(IsConstantText(AUnit, LNode.ChildByField('lhs')) and IsConstantText(AUnit, LNode.ChildByField('rhs')));
  Result:= (LNode.NodeType = 'literalString') or AUnit.IsConstantName(LNode);
end;

function CheckFormatCut(AUnit: TBugShapeUnit): TArray<TLintFinding>;
begin
  Result:= nil;
  var LReader: TConstReader:= TConstReader.Create(AUnit.Ctx.Store, AUnit.Ctx.LibStore);
  try
    for var LCall: TTSNode in AUnit.Nodes('exprCall') do
    begin
      var LArg: TTSNode:= FormatArgument(AUnit, LCall);
      var LText, LPiece, LSays: string;
      if LArg.IsNull or not IsConstantText(AUnit, LArg) or not LReader.TryValue(AUnit.Text(LArg), AUnit.Ctx.FileId, '', LText)
        or not LText.StartsWith(IS_TEXT) then Continue;
      case FirstFault(LText.Substring(Length(IS_TEXT)), LPiece) of
        ffRaises: LSays:= 'Format raises EConvertError at "%s", which is no conversion.';
        ffCuts  : LSays:= 'Format ends the text at "%s" without an error: what follows is lost, values too.';
        ffAtEnd : LSays:= 'Format drops the "%s" at the end of the text without an error.';
      else Continue;
      end;
      LPiece:= LPiece.Replace(#13, ' ').Replace(#10, ' ').Replace(#9, ' ');
      Result:= Result + [AUnit.Finding(RULE_FORMAT_SPECIFIER_INVALID, LArg, Format(LSays, [LPiece]) + ADVICE)];
    end;
  finally
    LReader.Free;
  end;
end;

end.
