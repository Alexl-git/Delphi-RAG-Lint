unit DLT.V171parsplit.SourceTree;

/// <summary>1.71 PARSPLIT: the syntax tree a parse hands out (TParseResult.SourceTree).</summary>
/// <remarks>New test (no PowerShell runner). Category v171parsplit.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>What ISourceTree promises: the bytes, the tree, and its lifetime.</summary>
  [TestFixture]
  [Category('v171parsplit')]
  TDLV171SourceTreeTest = class
  public
    /// <summary>S1: the Delphi parser hands out its tree and the bytes the nodes index.</summary>
    [Test] procedure S1_TreeAndBytes;
    /// <summary>S2: the bytes are the normalised ones (a lone CR becomes LF), not the caller's.</summary>
    [Test] procedure S2_BytesAreNormalised;
    /// <summary>S3: a copy of the result keeps the tree alive after the original let go.</summary>
    [Test] procedure S3_CopyKeepsTree;
    /// <summary>S4: a parser without a Delphi tree hands out nil.</summary>
    [Test] procedure S4_OtherParserHasNone;
  end;

implementation

uses
  System.SysUtils,
  TreeSitter,
  DRagLint.Core.Interfaces,
  DRagLint.Parser.Delphi13,
  DRagLint.Parser.DFM;

const
  UNIT_TEXT = 'unit U;'#10'interface'#10'implementation'#10'end.'#10;

function ParsePas(const pText: string): TParseResult;
begin
  var P: IParser:= TDelphi13Parser.Create;
  Result:= P.Parse(TEncoding.UTF8.GetBytes(pText), 'U.pas');
end;

function TreeOf(const pResult: TParseResult): ISourceTree;
begin
  if not Supports(pResult.SourceTree, ISourceTree, Result) then Result:= nil;
end;

procedure TDLV171SourceTreeTest.S1_TreeAndBytes;
begin
  var T: ISourceTree:= TreeOf(ParsePas(UNIT_TEXT));
  Assert.IsNotNull(T, 'the Delphi parser hands out its tree');
  Assert.AreEqual(UNIT_TEXT, TEncoding.UTF8.GetString(T.Src));
  Assert.IsFalse(T.Tree.RootNode.HasError, 'a clean unit');
  Assert.AreEqual<Integer>(Length(T.Src), Integer(T.Tree.RootNode.EndByte), 'the root node spans the bytes');
end;

procedure TDLV171SourceTreeTest.S2_BytesAreNormalised;
begin
  var T: ISourceTree:= TreeOf(ParsePas(StringReplace(UNIT_TEXT, #10, #13, [])));
  Assert.IsNotNull(T);
  Assert.AreEqual(UNIT_TEXT, TEncoding.UTF8.GetString(T.Src));
end;

procedure TDLV171SourceTreeTest.S3_CopyKeepsTree;
var
  Original: TParseResult;
  Copied  : TParseResult;
begin
  Original:= ParsePas(UNIT_TEXT);
  Copied  := Original;
  Original:= Default(TParseResult);
  var T: ISourceTree:= TreeOf(Copied);
  Assert.IsNotNull(T);
  Assert.AreEqual<Integer>(Length(T.Src), Integer(T.Tree.RootNode.EndByte));
  Assert.IsTrue(T.Tree.RootNode.NamedChildCount > 0, 'the nodes are still readable');
end;

procedure TDLV171SourceTreeTest.S4_OtherParserHasNone;
begin
  var P: IParser:= TDFMParser.Create;
  var R: TParseResult:= P.Parse(TEncoding.UTF8.GetBytes('object F: TF'#10'end'#10), 'U.dfm');
  Assert.IsTrue(R.SourceTree = nil);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV171SourceTreeTest);

end.