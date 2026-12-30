unit DRagLint.V314.CharBuffers;

{ buffer-length-in-bytes: GetModuleFileName(0, Buf, SizeOf(Buf)) with Buf: array of Char. The routine counts characters, SizeOf counts
  bytes, and a Char has two of them since Delphi 2009: the routine is told that the buffer is twice as long as it is. }

interface

uses
  System.Generics.Collections
  , DRagLint.Core.Model
  , DRagLint.V210.Ast  // dl:unit DRagLint.V210.Ast accepted -- the unit holds the names of the syntax nodes every tree rule reads
  ;

const
  /// <summary>Rule id: the length of a character buffer given in bytes.</summary>
  RULE_BUFFER_BYTES = 'buffer-length-in-bytes';

/// <summary>Reports calls that give SizeOf of a wide character array where the routine wants a number of characters.</summary>
/// <param name="AUnit">The unit being linted.</param>
/// <param name="AOut">Receives the findings, one per call.</param>
/// <remarks>Only routines from a list; the buffer is an array of Char or WideChar whose declaration is seen. Silent for the A forms, for an
/// array of AnsiChar and when the size is divided.</remarks>
procedure ScanBufferLengths(const AUnit: TV210Unit; const AOut: TList<TLintFinding>);

implementation

uses
  System.SysUtils
  , System.StrUtils
  , System.RegularExpressions
  , DRagLint.Core.NameRegEx  // TRegEx knows the letters of every alphabet
  , TreeSitter
  , DRagLint.V311.CallFacts
  , DRagLint.V314.GapText
  ;

const
  { Windows and RTL routines whose length argument counts characters; the W forms are asked by the name without the W }
  COUNT_CHARS: array[0..42] of string = ('getmodulefilename', 'getmodulefilenameex', 'getmodulebasename', 'getwindowtext', 'getclassname',
    'gettemppath', 'getwindowsdirectory', 'getsystemdirectory', 'getsystemwindowsdirectory', 'getcurrentdirectory', 'loadstring',
    'getprivateprofilestring', 'getprivateprofilesection', 'getprivateprofilesectionnames', 'getprofilestring', 'getprofilesection',
    'getlocaleinfo', 'getdateformat', 'gettimeformat', 'getnumberformat', 'getcurrencyformat', 'formatmessage', 'getmenustring',
    'getkeynametext', 'expandenvironmentstrings', 'getenvironmentvariable', 'getfullpathname', 'getshortpathname', 'getlongpathname',
    'dragqueryfile', 'getvolumeinformation', 'getclipboardformatname', 'searchpath', 'globalgetatomname', 'getdlgitemtext', 'charupperbuff',
    'charlowerbuff', 'multibytetowidechar', 'strlcopy', 'strplcopy', 'strlcat', 'strlfmt', 'setstring');
  { a method of TControl }
  GET_TEXT = 'gettextbuf';
  WIDE_FORM = 'w';
  F_SIZEOF = 'sizeof';
  READS_ONLY: array[0..0] of string = ('setstring');
  MSG = '%s counts characters, and SizeOf(%s) is a number of bytes, twice as many: %s. Write Length(%s)';
  MSG_WRITES = 'a long text is written past the end of the buffer';
  MSG_READS = 'the text is taken from beyond the end of the buffer';

{ The name of the buffer: Buf, @Buf, Buf[0], @Buf[0], PChar(@Buf). }
function BufferOf(const AUnit: TV210Unit; const AArg: TTSNode): TTSNode;
begin
  Result:= V210Unwrap(AArg);
  if (not Result.IsNull) and (Result.NodeType = V210_CALL) and MatchStr(AUnit.Low(Result.ChildByField(V210_F_ENTITY)), ['pchar', 'pwidechar']) and
    (Length(V210Args(Result)) = 1) then Result:= V210Unwrap(V210Args(Result)[0]);
  if (not Result.IsNull) and (Result.NodeType = V210_UNARY) and AUnit.Text(Result).StartsWith('@') then
    Result:= V210Unwrap(Result.ChildByField('operand'));
  if (not Result.IsNull) and (Result.NodeType = GAP_SUBSCRIPT) then Result:= V210Unwrap(Result.ChildByField(V210_F_ENTITY));
end;

{ True when AArg holds SizeOf(AName) and does not turn it into a number of characters. }
function IsByteSize(const AUnit: TV210Unit; const AArg: TTSNode; const AName: string): Boolean;
begin
  Result:= False;
  if TRegEx.IsMatch(AUnit.Low(AArg), '\b(?:div|shr)\b|/') then Exit;
  var LTop: TTSNode:= V210Unwrap(AArg);
  { the SizeOf inside another call is the business of that call }
  if (LTop.NodeType = V210_CALL) and not MatchStr(AUnit.Low(LTop.ChildByField(V210_F_ENTITY)), [F_SIZEOF, 'pred']) then Exit;
  for var LCall: TTSNode in NodesOf(AArg, V210_CALL) do
    if (AUnit.Low(LCall.ChildByField(V210_F_ENTITY)) = F_SIZEOF) and (Length(V210Args(LCall)) = 1) and
      (AUnit.Low(V210Unwrap(V210Args(LCall)[0])) = AName) then Exit(True);
end;

function CountsCharacters(const AUnit: TV210Unit; const ACall: TTSNode): Boolean;
begin
  if AUnit.Low(V210Leaf(ACall)) = GET_TEXT then Exit(True);
  var LName: string:= SystemCallName(AUnit, ACall);
  Result:= MatchStr(LName, COUNT_CHARS) or (LName.EndsWith(WIDE_FORM) and MatchStr(LName.Substring(0, LName.Length - 1), COUNT_CHARS));
end;

{ The buffer whose byte size the call gets; a null node when there is none. }
function WrongBuffer(const AText: TGapText; const ACall: TTSNode): TTSNode;
begin
  Result:= Default(TTSNode);
  var LArgs: TArray<TTSNode>:= V210Args(ACall);
  var LIsBuffer: TRegEx:= TRegEx.Create('^(?:packed)?array\[[^\]]*\]of(?:wide)?char$');
  for var LArg: TTSNode in LArgs do
  begin
    var LBuffer: TTSNode:= BufferOf(AText.Source, LArg);
    if LBuffer.IsNull or not MatchStr(LBuffer.NodeType, [V210_IDENT, V210_DOT]) then Continue;
    if not LIsBuffer.IsMatch(AText.TypeOf(LBuffer)) then Continue;
    for var LSize: TTSNode in LArgs do
      if not V210Same(LSize, LArg) and IsByteSize(AText.Source, LSize, AText.Source.Low(LBuffer)) then Exit(LBuffer);
  end;
end;

procedure ScanBufferLengths(const AUnit: TV210Unit; const AOut: TList<TLintFinding>);
begin
  var LText: TGapText:= TGapText.Create(AUnit);
  try
    for var LCall: TTSNode in NodesOf(AUnit.Root, V210_CALL) do
    begin
      if not AUnit.Low(LCall).Contains(F_SIZEOF) or not CountsCharacters(AUnit, LCall) then Continue;
      var LBuffer: TTSNode:= WrongBuffer(LText, LCall);
      if LBuffer.IsNull then Continue;
      var LName: string:= AUnit.Text(LBuffer);
      var LHarm: string:= if MatchStr(AUnit.Low(V210Leaf(LCall)), READS_ONLY) then MSG_READS else MSG_WRITES;
      AOut.Add(AUnit.Finding(RULE_BUFFER_BYTES, V210_WARNING, Format(MSG, [AUnit.Text(V210Leaf(LCall)), LName, LHarm, LName]), LCall));
    end;
  finally
    LText.Free;
  end;
end;

end.
