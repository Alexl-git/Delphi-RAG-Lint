unit DLT.V290encproof.Lsp;

/// <summary>2.9 ENCPROOF29: the edits the language server hands to an editor. Their columns count UTF-16 units; applied to the
/// buffer they must give the text of the ASCII twin with the real word put in.</summary>
/// <remarks>Category v290encproof. The server is spawned: it reads stdin.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Quick fixes and rename through the server, with text outside ASCII before the edited place.</summary>
  [TestFixture]
  [Category('v290encproof')]
  TDLV290EncProofLspTest = class
  public
    /// <summary>A "Fix:" action of textDocument/codeAction.</summary>
    /// <param name="pRule">The rule.</param>
    /// <param name="pNeedle">Text of the line.</param>
    [Test]
    [TestCase('mixed-case-hex', 'mixed-case-hex,$Ff')]
    [TestCase('length-zero-compare', 'length-zero-compare,Length(Str) = 0')]
    [TestCase('deprecated-rtl-function', 'deprecated-rtl-function,StrPas(P)')]
    procedure FixAction(const pRule, pNeedle: string);
    /// <summary>textDocument/rename of a routine.</summary>
    [Test] procedure Rename;
  end;

implementation

uses
  System.SysUtils,
  System.StrUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  System.Generics.Defaults,
  DLT.Paths,
  DLT.WorkDir,
  DLT.T4f.Common,
  DLT.V290encproof.Core;

const
  { # is a line end; the word stands before every edited place }
  SOURCE = 'unit uFx;##interface##function Probe(const S: string; P: PChar): Integer;##implementation##function Probe(const S: string; P: PChar): Integer;#' +
    'var#  Str: string;#begin#  {Qzqjx} Result:= $Ff;#  Str:= S;#  {Qzqjx Qzqjx} if Length(Str) = 0 then Result:= 0; // Qzqjx#  {Qzqjx} Str:= StrPas(P) + ''Qzqjx'';#' +
    '  {Qzqjx} if Str = ''Qzqjx'' then Result:= Probe(''Qzqjx'', P) + Probe(S, P);#end;##end.#';
  ANSWER = 11;
  KINDS: array[0..2] of TEncKind = (ekUtf8Latin, ekUtf8Cyrillic, ekUtf8Astral);

type
  TEdit = record
    Line, FromCol, ToLine, ToCol: Integer;
    Text: string;
  end;

function Field(const pValue: TJSONValue; const pPath: string): string;
begin
  if not pValue.TryGetValue<string>(pPath, Result) then Result:= '';
end;

{ every edit of a WorkspaceEdit, the last place first }
function EditsOf(const pEdit: TJSONValue): TArray<TEdit>;
begin
  Result:= nil;
  var Lists: TArray<TJSONValue>:= nil;
  var Changes: TJSONObject;
  if pEdit.TryGetValue<TJSONObject>('changes', Changes) then
    for var Pair: TJSONPair in Changes do Lists:= Lists + [Pair.JsonValue];
  var Docs: TJSONArray;
  if pEdit.TryGetValue<TJSONArray>('documentChanges', Docs) then
    for var D: TJSONValue in Docs do Lists:= Lists + [D.FindValue('edits')];
  for var L: TJSONValue in Lists do
    for var E: TJSONValue in L as TJSONArray do
    begin
      var One: TEdit;
      One.Line   := StrToInt(Field(E, 'range.start.line'));
      One.FromCol:= StrToInt(Field(E, 'range.start.character'));
      One.ToLine := StrToInt(Field(E, 'range.end.line'));
      One.ToCol  := StrToInt(Field(E, 'range.end.character'));
      One.Text   := Field(E, 'newText');
      Result:= Result + [One];
    end;
  TArray.Sort<TEdit>(Result, TComparer<TEdit>.Construct(
    function(const pA, pB: TEdit): Integer
    begin
      Result:= if pA.Line <> pB.Line then pB.Line - pA.Line else pB.FromCol - pA.FromCol;
    end));
end;

{ as an editor does it: columns are UTF-16 units }
function Applied(const pText: string; const pEdits: TArray<TEdit>): string;

  function Offset(const pNow: string; pLine, pCol: Integer): Integer;
  begin
    Result:= 0;
    for var I: Integer:= 1 to pLine do Result:= PosEx(#13#10, pNow, Result + 1) + 1;
    Result:= Result + pCol;
  end;

begin
  Result:= pText;
  for var E: TEdit in pEdits do
  begin
    var A: Integer:= Offset(Result, E.Line, E.FromCol);
    var B: Integer:= Offset(Result, E.ToLine, E.ToCol);
    Result:= Copy(Result, 1, A) + E.Text + Copy(Result, B + 1, MaxInt);
  end;
end;

{ one session: the buffer is opened, one request is asked. '' = no edit was offered }
function EditedBy(const pText, pNeedle, pRule: string): string;
begin
  Result:= '';
  var Work: string:= TDLWorkDir.New('enclsp');
  try
    var Path: string:= TPath.Combine(Work, 'uFx.pas');
    TFile.WriteAllBytes(Path, EncBytes(pText, ekBomCyrillic));
    var Db: string:= TPath.Combine(Work, 'p.sqlite');
    TT4fRpc.RunText(TDLPaths.EngineExe, ['index', Work, '--db', Db, '--library-db', 'none'], '', Work);
    var Before: string:= pText.Substring(0, pText.IndexOf(pNeedle));
    var Line: Integer:= Length(Before.Split([#13#10])) - 1;
    var Col: Integer:= Before.Length - (Before.LastIndexOf(#10) + 1);
    var Uri: string:= TT4fRpc.JStr(TT4fRpc.FileUri(Path));
    var Open: TT4fLspReq:= TT4fLspReq.Note('textDocument/didOpen', '{"textDocument":{"uri":' + Uri + ',"languageId":"pascal","version":1,"text":' + TT4fRpc.JStr(pText) + '}}');
    var Place: string:= Format('{"line":%d,"character":%d}', [Line, Col]);
    var Ask: TT4fLspReq;
    if pRule = '' then Ask:= TT4fLspReq.Req('textDocument/rename', '{"textDocument":{"uri":' + Uri + '},"position":' + Place + ',"newName":"Tested"}')
    else
      Ask:= TT4fLspReq.Req('textDocument/codeAction', '{"textDocument":{"uri":' + Uri + '},"range":{"start":' + Place + ',"end":' + Place + '},"context":{"diagnostics":[' +
        '{"range":{"start":' + Place + ',"end":' + Place + '},"severity":2,"source":"drag-lint","code":"' + pRule + '","message":"m"}]}}');
    var R: TT4fRpcResult:= TT4fRpc.LspSession(TDLPaths.EngineExe, Work, Db, [Open, Ask], ['--full-rules']);
    try
      var Answer: TJSONValue:= R.ResultOf(ANSWER);
      if Answer = nil then Exit;
      if pRule = '' then
      begin
        var All: TArray<TEdit>:= EditsOf(Answer);
        if Length(All) > 0 then Result:= Applied(pText, All);
        Exit;
      end;
      if Answer is TJSONArray then
        for var A: TJSONValue in TJSONArray(Answer) do
          if Field(A, 'title').StartsWith('Fix: ' + pRule) then Exit(Applied(pText, EditsOf(A.FindValue('edit'))));
    finally
      R.Free;
    end;
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

procedure CompareTwin(const pNeedle, pRule: string);
begin
  var Text: string:= SOURCE.Replace('#', #13#10);
  var Twin: string:= EditedBy(Text, pNeedle, pRule);
  Assert.AreNotEqual('', Twin, 'control: the server offers the edit for the ASCII twin');
  Assert.AreNotEqual(Text, Twin, 'control: the edit changes the twin');
  for var Kind: TEncKind in KINDS do
    Assert.AreEqual(Twin.Replace(ENC_WORD, EncWord(Kind)), EditedBy(Text.Replace(ENC_WORD, EncWord(Kind)), pNeedle, pRule), False, ENC_KIND_NAMES[Kind]);
end;

procedure TDLV290EncProofLspTest.FixAction(const pRule, pNeedle: string);
begin
  CompareTwin(pNeedle, pRule);
end;

procedure TDLV290EncProofLspTest.Rename;
begin
  CompareTwin('Probe(S, P)', '');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV290EncProofLspTest);

end.
