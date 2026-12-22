unit DLT.V220lsps01.HoverParse;

/// <summary>2.2 typefacts slice S0: the hover-reply parser (DRagLint.LSP.TypeFacts) on RECORDED DelphiLSP answers.</summary>
/// <remarks>Every reply below is a verbatim `result` of Delphi 13 bin64\DelphiLSP.exe textDocument/hover, recorded on
/// 2026-12-21 (a copy of src\tools\featuregen, and one dataset accessor of an application project); only the folder of
/// the two project-local links is shortened to C:/fx/proj. Pure: no process, no database. Category v220lsps01.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>One case per declaration shape DelphiLSP answered with.</summary>
  [TestFixture]
  [Category('v220lsps01')]
  TDLV220Lsps01HoverParseTest = class
  public
    /// <summary>class function with an RTL link: kind, owner, member, result type, bare-name link and line.</summary>
    [Test] procedure ClassFunctionWithLink;
    /// <summary>A property with a full-path link: type Int64, owner TField, the decoded path.</summary>
    [Test] procedure PropertyWithFullPathLink;
    /// <summary>A constructor: no type; a default value with '=' inside the parameter list is not the type separator.</summary>
    [Test] procedure ConstructorWithDefaultParameter;
    /// <summary>A generic owner keeps its type arguments (the dot inside them is not the member dot).</summary>
    [Test] procedure GenericOwner;
    /// <summary>A generic method name: Sort&lt;T&gt; is the member, procedure has no type.</summary>
    [Test] procedure GenericClassProcedure;
    /// <summary>type: the type text is the declared name itself.</summary>
    [Test] procedure TypeDeclaration;
    /// <summary>A local variable: kind var, type Integer, project-local link.</summary>
    [Test] procedure LocalVariable;
    /// <summary>A unit-level function returning a generic array.</summary>
    [Test] procedure UnitFunctionGenericResult;
    /// <summary>A hover without a link (enum constant): answered, no declaration path, no type.</summary>
    [Test] procedure ConstWithoutLink;
    /// <summary>A function without owner or parameters (helper method): result type string.</summary>
    [Test] procedure ParameterlessFunction;
    /// <summary>result null (operators, literals): outcome null, nothing else.</summary>
    [Test] procedure NullResult;
    /// <summary>A hover with no fenced block and no text: null, not answered.</summary>
    [Test] procedure EmptyContents;
    /// <summary>A MarkedString array (older servers): the declaration is read from the code item.</summary>
    [Test] procedure MarkedStringArray;
    /// <summary>A definition Location and a LocationLink array give path and 1-based line.</summary>
    [Test] procedure DefinitionReplies;
    /// <summary>An indexed property: the index list is skipped, the type is after it.</summary>
    [Test] procedure IndexedPropertySignature;
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  DRagLint.LSP.TypeFacts;

const
  R_JOIN = '{"contents":{"kind":"markdown","value":"[System.SysUtils.pas:31228](file:///System.SysUtils.pas#31228)\r\n\r\n```\r\n' +
    'class function TStringHelper.Join(const Separator: string; const Values: array of string): string\r\n```\r\n\r\n"}}';
  R_ASLARGEINT = '{"contents":{"kind":"markdown","value":"[Data.DB.pas:765](file:///c%3A/program%20files%20%28x86%29/embarcadero/' +
    'studio/37.0/source/data/Data.DB.pas#765)\r\n\r\n```\r\nproperty TField.AsLargeInt: Int64\r\n```\r\n\r\n"}}';
  R_REGEX_CREATE = '{"contents":{"kind":"markdown","value":"[System.RegularExpressions.pas:138](file:///System.RegularExpressions.pas#138)' +
    '\r\n\r\n```\r\nconstructor TRegEx.Create(const Pattern: string; Options: TRegExOptions = [roNotEmpty])\r\n```\r\n\r\n"}}';
  R_LIST_CREATE = '{"contents":{"kind":"markdown","value":"[System.Generics.Collections.pas:5505](file:///System.Generics.Collections.pas#5505)' +
    '\r\n\r\n```\r\nconstructor TList<FeatureGen.Audit.TAuditFinding>.Create\r\n```\r\n\r\n"}}';
  R_SORT = '{"contents":{"kind":"markdown","value":"[System.Generics.Collections.pas:1552](file:///System.Generics.Collections.pas#1552)' +
    '\r\n\r\n```\r\nclass procedure TArray.Sort<T>(var Values: array of T)\r\n```\r\n\r\n"}}';
  R_TYPE = '{"contents":{"kind":"markdown","value":"[System.RegularExpressions.pas:127](file:///System.RegularExpressions.pas#127)' +
    '\r\n\r\n```\r\ntype System.RegularExpressions.TRegEx = record\r\n```\r\n\r\n"}}';
  R_VAR = '{"contents":{"kind":"markdown","value":"[DRagLint.Console.Model.pas:280](file:///C%3A/fx/proj/src/tools/dl-console/' +
    'DRagLint.Console.Model.pas#280)\r\n\r\n```\r\nvar A: Integer\r\n```\r\n\r\n"}}';
  R_UNITFUNC = '{"contents":{"kind":"markdown","value":"[DRagLint.Console.Model.pas:176](file:///C%3A/fx/proj/src/tools/dl-console/' +
    'DRagLint.Console.Model.pas#176)\r\n\r\n```\r\nfunction DRagLint.Console.Model.Alternatives(const pText: string): TArray<string>\r\n```\r\n\r\n"}}';
  R_CONST = '{"contents":{"kind":"markdown","value":"```\r\nconst TStringSplitOptions.ExcludeEmpty = TStringSplitOptions(1)\r\n```\r\n\r\n"}}';
  R_TRIMLEFT = '{"contents":{"kind":"markdown","value":"[System.SysUtils.pas:32433](file:///System.SysUtils.pas#32433)\r\n\r\n```\r\n' +
    'function TStringHelper.TrimLeft: string\r\n```\r\n\r\n"}}';

{ Parses pJson as a hover result; pJson 'null' gives TJSONNull. }
function Parse(const pJson: string; out pFact: TTypeFact): Boolean;
begin
  pFact:= Default(TTypeFact);
  var J: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  try
    Assert.IsNotNull(J, 'premise: the recorded reply is JSON');
    Result:= ParseHoverReply(J, pFact);
  finally
    J.Free;
  end;
end;

procedure Check(const pJson, pKind, pOwner, pMember, pType: string);
var
  F: TTypeFact;
begin
  Assert.IsTrue(Parse(pJson, F), 'answered');
  Assert.AreEqual('answered', OutcomeName(F.Outcome));
  Assert.AreEqual(pKind, F.DeclKind, 'kind of ' + F.Signature);
  Assert.AreEqual(pOwner, F.OwnerQName, 'owner of ' + F.Signature);
  Assert.AreEqual(pMember, F.MemberName, 'member of ' + F.Signature);
  Assert.AreEqual(pType, F.LspTypeText, 'type of ' + F.Signature);
end;

procedure TDLV220Lsps01HoverParseTest.ClassFunctionWithLink;
var
  F: TTypeFact;
begin
  Check(R_JOIN, 'class function', 'TStringHelper', 'Join', 'string');
  Parse(R_JOIN, F);
  Assert.AreEqual('class function TStringHelper.Join(const Separator: string; const Values: array of string): string', F.Signature);
  Assert.AreEqual('System.SysUtils.pas', F.DeclPath, 'a bare-name link stays a bare name');
  Assert.AreEqual(31228, F.DeclLine);  // dl:ok large-magic-number@6c86 -- REVIEWED 2026-12-21 LZ22-7: fixture value
end;

procedure TDLV220Lsps01HoverParseTest.PropertyWithFullPathLink;
var
  F: TTypeFact;
begin
  Check(R_ASLARGEINT, 'property', 'TField', 'AsLargeInt', 'Int64');
  Parse(R_ASLARGEINT, F);
  Assert.AreEqual('c:\program files (x86)\embarcadero\studio\37.0\source\data\Data.DB.pas', F.DeclPath);  // dl:ok hardcoded-absolute-path@e0ef -- REVIEWED 2026-12-21 LZ22-7: fixture value
  Assert.AreEqual(765, F.DeclLine);  // dl:ok large-magic-number@6ca9 -- REVIEWED 2026-12-21 LZ22-7: fixture value
end;

procedure TDLV220Lsps01HoverParseTest.ConstructorWithDefaultParameter;
begin
  Check(R_REGEX_CREATE, 'constructor', 'TRegEx', 'Create', '');
end;

procedure TDLV220Lsps01HoverParseTest.GenericOwner;
begin
  Check(R_LIST_CREATE, 'constructor', 'TList<FeatureGen.Audit.TAuditFinding>', 'Create', '');
end;

procedure TDLV220Lsps01HoverParseTest.GenericClassProcedure;
begin
  Check(R_SORT, 'class procedure', 'TArray', 'Sort<T>', '');
end;

procedure TDLV220Lsps01HoverParseTest.TypeDeclaration;
begin
  Check(R_TYPE, 'type', 'System.RegularExpressions', 'TRegEx', 'System.RegularExpressions.TRegEx');
end;

procedure TDLV220Lsps01HoverParseTest.LocalVariable;
var
  F: TTypeFact;
begin
  Check(R_VAR, 'var', '', 'A', 'Integer');
  Parse(R_VAR, F);
  Assert.AreEqual('C:\fx\proj\src\tools\dl-console\DRagLint.Console.Model.pas', F.DeclPath);  // dl:ok hardcoded-absolute-path@08b5 -- REVIEWED 2026-12-21 LZ22-7: fixture value
  Assert.AreEqual(280, F.DeclLine);  // dl:ok large-magic-number@33e1 -- REVIEWED 2026-12-21 LZ22-7: fixture value
end;

procedure TDLV220Lsps01HoverParseTest.UnitFunctionGenericResult;
begin
  Check(R_UNITFUNC, 'function', 'DRagLint.Console.Model', 'Alternatives', 'TArray<string>');
end;

procedure TDLV220Lsps01HoverParseTest.ConstWithoutLink;
var
  F: TTypeFact;
begin
  Check(R_CONST, 'const', 'TStringSplitOptions', 'ExcludeEmpty', '');
  Parse(R_CONST, F);
  Assert.AreEqual('', F.DeclPath, 'no link, no path');
  Assert.AreEqual(0, F.DeclLine);
end;

procedure TDLV220Lsps01HoverParseTest.ParameterlessFunction;
begin
  Check(R_TRIMLEFT, 'function', 'TStringHelper', 'TrimLeft', 'string');
end;

procedure TDLV220Lsps01HoverParseTest.NullResult;
var
  F: TTypeFact;
begin
  Assert.IsFalse(Parse('null', F));
  Assert.AreEqual('null', OutcomeName(F.Outcome));
  Assert.AreEqual('', F.Signature);
  F:= Default(TTypeFact);
  Assert.IsFalse(ParseHoverReply(nil, F), 'nil is no hover');
  Assert.AreEqual('null', OutcomeName(F.Outcome));
end;

procedure TDLV220Lsps01HoverParseTest.EmptyContents;
var
  F: TTypeFact;
begin
  Assert.IsFalse(Parse('{"contents":{"kind":"markdown","value":""}}', F));
  Assert.AreEqual('null', OutcomeName(F.Outcome));
  Assert.IsFalse(Parse('{"contents":[]}', F));
end;

procedure TDLV220Lsps01HoverParseTest.MarkedStringArray;
var
  F: TTypeFact;
begin
  Assert.IsTrue(Parse('{"contents":["[U.pas:3](file:///C%3A/fx/U.pas#3)",{"language":"delphi","value":"var X: Double"}]}', F));
  Assert.AreEqual('var', F.DeclKind);
  Assert.AreEqual('Double', F.LspTypeText);
  Assert.AreEqual('C:\fx\U.pas', F.DeclPath);  // dl:ok hardcoded-absolute-path@8384 -- REVIEWED 2026-12-21 LZ22-7: fixture value
  Assert.AreEqual(3, F.DeclLine);
end;

procedure TDLV220Lsps01HoverParseTest.DefinitionReplies;
var
  F: TTypeFact;
begin
  F:= Default(TTypeFact);
  var J: TJSONValue:= TJSONObject.ParseJSONValue('{"uri":"file:///c%3A/program%20files%20%28x86%29/embarcadero/studio/37.0/source/' +
    'data/Data.DB.pas","range":{"start":{"line":764,"character":0},"end":{"line":764,"character":0}}}');
  try
    Assert.IsTrue(ParseDefinitionReply(J, F), 'recorded Location');
  finally
    J.Free;
  end;
  Assert.AreEqual('c:\program files (x86)\embarcadero\studio\37.0\source\data\Data.DB.pas', F.DeclPath);  // dl:ok hardcoded-absolute-path@e0ef -- REVIEWED 2026-12-21 LZ22-7: fixture value
  Assert.AreEqual(765, F.DeclLine, '0-based 764 is line 765');  // dl:ok large-magic-number@388f -- REVIEWED 2026-12-21 LZ22-7: fixture value
  J:= TJSONObject.ParseJSONValue('[{"targetUri":"file:///C%3A/fx/U.pas","targetSelectionRange":{"start":{"line":9,"character":2}}}]');
  try
    Assert.IsTrue(ParseDefinitionReply(J, F), 'LocationLink[]');
  finally
    J.Free;
  end;
  Assert.AreEqual(10, F.DeclLine);
  J:= TJSONObject.ParseJSONValue('[]');
  try
    Assert.IsFalse(ParseDefinitionReply(J, F), 'no location');
  finally
    J.Free;
  end;
end;

procedure TDLV220Lsps01HoverParseTest.IndexedPropertySignature;
var
  F: TTypeFact;
begin
  F:= Default(TTypeFact);
  ParseSignature('property TStrings.Strings[Index: Integer]: string read Get write Put; default', F);
  Assert.AreEqual('property', F.DeclKind);
  Assert.AreEqual('TStrings', F.OwnerQName);
  Assert.AreEqual('Strings', F.MemberName);
  Assert.AreEqual('string', F.LspTypeText);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV220Lsps01HoverParseTest);

end.
