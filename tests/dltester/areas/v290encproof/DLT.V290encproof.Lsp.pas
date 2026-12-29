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
    /// <summary>Lets the rename engine write without the platform library, so that the machine's manifest does not matter.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Takes the switch back.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>A "Fix:" action of textDocument/codeAction.</summary>
    /// <param name="pRule">The rule.</param>
    [Test]
    [TestCase('mixed-case-hex', 'mixed-case-hex')]
    [TestCase('length-zero-compare', 'length-zero-compare')]
    [TestCase('deprecated-rtl-function', 'deprecated-rtl-function')]
    procedure FixAction(const pRule: string);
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
  Winapi.Windows,
  DLT.Paths,
  DLT.WorkDir,
  DLT.T4f.Common,
  DLT.V290encproof.Core;

const
  UNGATED = 'DRAGLINT_RENAME_TEST_UNGATED';
  { # is a line end; the word stands before every edited place }
  SOURCE = 'unit uFx;##interface##function Probe(const S: string; P: PChar): Integer;##implementation##function Probe(const S: string; P: PChar): Integer;#' +
    'var#  Str: string;#begin#  {Qzqjx} Result:= $Ff;#  Str:= S;#  {Qzqjx Qzqjx} if Length(Str) = 0 then Result:= 0; // Qzqjx#  {Qzqjx} Str:= StrPas(P) + ''Qzqjx'';#' +
    '  {Qzqjx} if Str = ''Qzqjx'' then Result:= Probe(''Qzqjx'', P) + Probe(S, P);#end;##end.#';
  { the requests of one session: rule and the text it points at; '' = rename }
  ASKS: array[0..3, 0..1] of string = (('mixed-case-hex', '$Ff'), ('length-zero-compare', 'Length(Str) = 0'), ('deprecated-rtl-function', 'StrPas(P)'), ('', 'Probe(S, P)'));
  FIRST_ANSWER = 11;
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

var
  GSaid: string; // what the server said when it gave no edit

{ one session: the buffer is opened and everything is asked. One text for each request; '' = no edit was offered }
function EditedBy(const pText: string): TArray<string>;
begin
  SetLength(Result, Length(ASKS));
  var Work: string:= TDLWorkDir.New('enclsp');
  try
    var Path: string:= TPath.Combine(Work, 'uFx.pas');
    TFile.WriteAllBytes(Path, EncBytes(pText, ekBomCyrillic));
    TFile.WriteAllText(TPath.Combine(Work, 'drag-lint-lint.json'), '{ "enabled": ["deprecated-rtl-function", "length-zero-compare"] }', TEncoding.ASCII); // OFF by default since 2.12
    var Db: string:= TPath.Combine(Work, 'p.sqlite');
    TT4fRpc.RunText(TDLPaths.EngineExe, ['index', Work, '--db', Db, '--library-db', 'none'], '', Work);
    var Uri: string:= TT4fRpc.JStr(TT4fRpc.FileUri(Path));
    var Send: TArray<TT4fLspReq>:= [TT4fLspReq.Note('textDocument/didOpen', '{"textDocument":{"uri":' + Uri + ',"languageId":"pascal","version":1,"text":' + TT4fRpc.JStr(pText) + '}}')];
    for var I: Integer:= 0 to High(ASKS) do
    begin
      var Needle: string:= ASKS[I, 1];
      var Before: string:= pText.Substring(0, pText.IndexOf(Needle));
      var Line: Integer:= Length(Before.Split([#13#10])) - 1;
      var Col: Integer:= Before.Length - (Before.LastIndexOf(#10) + 1);
      var Place: string:= Format('{"line":%d,"character":%d}', [Line, Col]);
      var Span: string:= Format('{"start":%s,"end":{"line":%d,"character":%d}}', [Place, Line, Col + Needle.Length]);
      if ASKS[I, 0] = '' then Send:= Send + [TT4fLspReq.Req('textDocument/rename', '{"textDocument":{"uri":' + Uri + '},"position":' + Place + ',"newName":"Tested"}')]
      else
        Send:= Send + [TT4fLspReq.Req('textDocument/codeAction', '{"textDocument":{"uri":' + Uri + '},"range":' + Span + ',"context":{"diagnostics":[' +
          '{"range":' + Span + ',"severity":2,"source":"drag-lint","code":"' + ASKS[I, 0] + '","message":"m"}]}}')];
    end;
    var R: TT4fRpcResult:= TT4fRpc.LspSession(TDLPaths.EngineExe, Work, Db, Send, ['--full-rules']);
    try
      for var I: Integer:= 0 to High(ASKS) do
      begin
        var Answer: TJSONValue:= R.ResultOf(FIRST_ANSWER + I);
        if Answer = nil then
        begin
          if R.ErrorOf(FIRST_ANSWER + I) <> nil then GSaid:= GSaid + ' ' + R.ErrorOf(FIRST_ANSWER + I).ToString;
          Continue;
        end;
        if ASKS[I, 0] = '' then
        begin
          var All: TArray<TEdit>:= EditsOf(Answer);
          if Length(All) > 0 then Result[I]:= Applied(pText, All);
        end
        else if Answer is TJSONArray then
          for var A: TJSONValue in TJSONArray(Answer) do
            if Field(A, 'title').StartsWith('Fix: ' + ASKS[I, 0]) then Result[I]:= Applied(pText, EditsOf(A.FindValue('edit')));
      end;
    finally
      R.Free;
    end;
  finally
    TDLWorkDir.Drop(Work);
  end;
end;

var
  { the answers for the twin, then for each of KINDS }
  GAnswers: TArray<TArray<string>>; // filled once, by the first test that runs

procedure CompareTwin(const pRule: string);
begin
  var Text: string:= SOURCE.Replace('#', #13#10);
  if GAnswers = nil then
  begin
    var Texts: TArray<TArray<string>>:= [EditedBy(Text)];
    for var Kind: TEncKind in KINDS do Texts:= Texts + [EditedBy(Text.Replace(ENC_WORD, EncWord(Kind)))];
    GAnswers:= Texts;
  end;
  for var I: Integer:= 0 to High(ASKS) do
    if ASKS[I, 0] = pRule then
    begin
      var Twin: string:= GAnswers[0][I];
      Assert.AreNotEqual('', Twin, 'control: the server offers the edit for the ASCII twin.' + GSaid);
      Assert.AreNotEqual(Text, Twin, False, 'control: the edit changes the twin');
      for var K: Integer:= 0 to High(KINDS) do
        Assert.AreEqual(Twin.Replace(ENC_WORD, EncWord(KINDS[K])), GAnswers[K + 1][I], False, ENC_KIND_NAMES[KINDS[K]]);
    end;
end;

procedure TDLV290EncProofLspTest.SetupFixture;
begin
  Winapi.Windows.SetEnvironmentVariable(UNGATED, '1');
end;

procedure TDLV290EncProofLspTest.TearDownFixture;
begin
  Winapi.Windows.SetEnvironmentVariable(UNGATED, nil);
end;

procedure TDLV290EncProofLspTest.FixAction(const pRule: string);
begin
  CompareTwin(pRule);
end;

procedure TDLV290EncProofLspTest.Rename;
begin
  CompareTwin('');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV290EncProofLspTest);

end.
