unit DLT.T5as4.DocXmlEscape;

/// <summary>Twin of run_doc_xml_escape.ps1: mined content in the managed doc block is XML-escaped, the generated doc comments are well-formed XML and a second apply is byte-identical.</summary>
/// <remarks>Fixture tests\autodoc\fixtures\docesc\esc.pas (OldEsc is `deprecated 'use A<B> & </remarks> instead'`). Sequence: index, document --unit --apply, re-index, document --unit --apply. 8 runner checks -> 8 tests, 1:1. The runner validates the doc lines with PowerShell [xml]; the twin parses the same wrapped text with the Delphi OmniXML DOM (Xml.omnixmldom, selected explicitly so no MSXML or COM is needed). Category t5as4.</remarks>

interface

uses
  DUnitX.TestFramework,  // dl:ok used-unit-not-resolvable@0925 -- REVIEWED 2026-12-07 DTEST5A: environment only: the unit is outside the lane index
  DLT.T2c4.Common;

type
  /// <summary>run_doc_xml_escape.ps1 twin.</summary>
  [TestFixture]
  [Category('t5as4')]
  TDLT5as4DocXmlEscapeTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Stages the fixture and runs the apply / re-index / apply sequence once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One runner Check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCase('apply #1: exit 0', 'c1')]
    [TestCase('has managed facts block (AUTO_BEGIN)', 'c2')]
    [TestCase('message is XML-escaped in managed block', 'c3')]
    [TestCase('raw unescaped message NOT in generated doc lines', 'c4')]
    [TestCase('hand-written summary preserved', 'c5')]
    [TestCase('hand-written remarks prose preserved', 'c6')]
    [TestCase('generated doc comments are well-formed XML', 'c7')]
    [TestCase('IDEMPOTENT: file bytes identical after run 2 vs run 1', 'c8')]
    procedure Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.RegularExpressions,
  Xml.XMLIntf,  // dl:ok used-unit-not-resolvable@0d65 -- REVIEWED 2026-12-07 DTEST5A: environment only: the unit is outside the lane index
  Xml.xmldom,  // dl:ok used-unit-not-resolvable@6c0f -- REVIEWED 2026-12-07 DTEST5A: environment only: the unit is outside the lane index
  Xml.omnixmldom,  // dl:ok used-unit-not-resolvable@1b7c -- REVIEWED 2026-12-07 DTEST5A: environment only: the unit is outside the lane index
  Xml.XMLDoc,  // dl:ok used-unit-not-resolvable@32f7 -- REVIEWED 2026-12-07 DTEST5A: environment only: the unit is outside the lane index
  DLT.FX,
  DLT.Doc1.Util;

/// <summary>DocXmlWellFormed: every run of /// lines (prefix and para tags stripped), wrapped in doc and root elements, parses as XML.</summary>
function DocXmlWellFormed(const pPath: string): Boolean;
begin
  var Sb: TStringBuilder:= TStringBuilder.Create;
  try
    var InBlock: Boolean:= False;
    for var Ln: string in TFile.ReadAllLines(pPath, TEncoding.ANSI) do
      if TRegEx.IsMatch(Ln, '^\s*///') then
      begin
        var Stripped: string:= TRegEx.Replace(TRegEx.Replace(Ln, '^\s*///\s?', ''), '</?para>', '');
        if not InBlock then
        begin
          Sb.Append('<doc>');
          InBlock:= True;
        end;
        Sb.AppendLine(Stripped);
      end
      else if InBlock then
      begin
        Sb.AppendLine('</doc>');
        InBlock:= False;
      end;
    if InBlock then
      Sb.AppendLine('</doc>');
    try
      DefaultDOMVendor:= sOmniXmlVendor;
      var Doc: IXMLDocument:= LoadXMLData('<root>' + Sb.ToString + '</root>');
      Result:= Doc.DocumentElement <> nil;
    except
      on Exception do
        Result:= False;
    end;
  finally
    Sb.Free;
  end;
end;

procedure TDLT5as4DocXmlEscapeTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Src: string;
  var Work: string:= TFX.Stage('t5esc', ['tests\autodoc\fixtures\docesc\esc.pas'], Src);
  var Target: string:= TPath.Combine(Src, 'esc.pas');
  var Db: string:= TPath.Combine(Work, 'docesc.sqlite');
  TFX.Index(Src, Db, Work);
  FRec.Add('c1', TFX.Document(['document', '--unit', Target, '--db', Db, '--apply'], Work).ExitCode = 0);
  var Source: string:= TD1.Get(Target);
  FRec.Add('c2', TD1.M(Source, '<!-- drag-lint:auto BEGIN -->'), Source);
  var DocLines: string:= '';
  for var Ln: string in TFile.ReadAllLines(Target, TEncoding.ANSI) do
    if TRegEx.IsMatch(Ln, '^\s*///') then
      DocLines:= DocLines + (if DocLines = '' then '' else #10) + Ln;
  FRec.Add('c3', TD1.M(DocLines, 'Deprecated: use A&lt;B&gt; &amp; &lt;/remarks&gt; instead'), DocLines);
  FRec.Add('c4', not TD1.M(DocLines, 'use A<B> & </remarks> instead'), DocLines);
  FRec.Add('c5', TD1.M(Source, 'Legacy entry point kept for callers not yet migrated'), Source);
  FRec.Add('c6', TD1.M(Source, 'prefer NewWay for A &lt;-&gt; B mapping'), Source);
  FRec.Add('c7', DocXmlWellFormed(Target), Source);
  var Bytes1: TBytes:= TFile.ReadAllBytes(Target);
  TFX.Index(Src, Db, Work);
  TFX.Document(['document', '--unit', Target, '--db', Db, '--apply'], Work);
  FRec.Add('c8', C4SameBytes(Bytes1, TFile.ReadAllBytes(Target)), TD1.Get(Target));
end;

procedure TDLT5as4DocXmlEscapeTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT5as4DocXmlEscapeTest.Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT5as4DocXmlEscapeTest);

end.
