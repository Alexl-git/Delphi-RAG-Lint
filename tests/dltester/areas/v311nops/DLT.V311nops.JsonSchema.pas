unit DLT.V311nops.JsonSchema;

/// <summary>DLT.JsonSchema finds each kind of fault in a CycloneDX document, and refuses a schema it does not understand.</summary>
/// <remarks>It took the place of Test-Json of PowerShell 7 in the tests of drag-lint sbom, which only show that a good document passes.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>A small good document and one fault of each kind.</summary>
  [TestFixture]
  [Category('v311nops')]
  TV311JsonSchemaTest = class
  public
    /// <summary>The document without a fault passes.</summary>
    [Test]
    procedure AGoodDocumentPasses;
    /// <summary>One change makes it invalid, and the answer names the place.</summary>
    /// <param name="pOld">Text of the good document.</param>
    /// <param name="pNew">What stands there instead.</param>
    /// <param name="pExpected">Part of the answer.</param>
    [Test]
    [TestCase('type', '"version": 1|"version": "1"|$.version: not of the type integer', '|')]
    [TestCase('minimum', '"version": 1|"version": 0|$.version: below 1', '|')]
    [TestCase('list of values', '"type": "library"|"type": "librarian"|$.components[0].type: "librarian" is not in the list', '|')]
    [TestCase('missing', '"name": "RTL"|"group": "RTL"|$.components[0]: "name" is missing', '|')]
    [TestCase('not allowed', '"version": 1|"version": 1, "colour": "red"|$: "colour" is not allowed', '|')]
    [TestCase('pattern', 'urn:uuid:3e671687|urn:uuid:3e67168|$.serialNumber: ', '|')]
    [TestCase('date', '2026-12-28T10:00:00Z|2026-12-28|is no date-time', '|')]
    [TestCase('day that is none', '2026-12-28T10:00:00Z|2026-02-30T10:00:00Z|is no date-time', '|')]
    [TestCase('hash through a pointer', 'da39a3ee5e6b4b0d3255bfef95601890|xyz|.hashes[0].content: ', '|')]
    [TestCase('licence of the second file', '"id": "MIT"|"id": "MITT"|$.components[0].licenses', '|')]
    [TestCase('twice the same', '"components": [|"components": [ {"type": "file", "name": "a"}, {"name": "a", "type": "file"}, |$.components: 0 and 1 are the same', '|')]
    [TestCase('no JSON', '"version": 1|"version": |no JSON', '|')]
    procedure AFaultIsFound(const pOld, pNew, pExpected: string);
    /// <summary>A word of a schema that is not known is an exception.</summary>
    [Test]
    procedure AnUnknownWordIsNotPassedOver;
  end;

implementation

uses
  System.SysUtils,
  DLT.JsonSchema,
  DLT.Paths;

const
  GOOD = '{"bomFormat": "CycloneDX", "specVersion": "1.6", "serialNumber": "urn:uuid:3e671687-395b-41f5-a30f-a58921a69b79", "version": 1, ' +
    '"metadata": {"timestamp": "2026-12-28T10:00:00Z"}, "components": [{"type": "library", "name": "RTL", "version": "37.0", ' +
    '"hashes": [{"alg": "MD5", "content": "da39a3ee5e6b4b0d3255bfef95601890"}], "licenses": [{"license": {"id": "MIT"}}]}]}';

function FaultOf(const pJson: string): string;
begin
  var Schema: TDLJsonSchema:= TDLJsonSchema.Create(TDLJsonSchema.CycloneDx(TDLPaths.Repo('tests\fixtures\sbom\schema')));
  try
    Result:= Schema.Check(pJson);
  finally
    Schema.Free;
  end;
end;

procedure TV311JsonSchemaTest.AGoodDocumentPasses;
begin
  Assert.AreEqual('', FaultOf(GOOD));
end;

procedure TV311JsonSchemaTest.AFaultIsFound(const pOld, pNew, pExpected: string);
begin
  Assert.Contains(GOOD, pOld, 'the case changes nothing');
  Assert.Contains(FaultOf(GOOD.Replace(pOld, pNew)), pExpected);
end;

procedure TV311JsonSchemaTest.AnUnknownWordIsNotPassedOver;
begin
  var Schema: TDLJsonSchema:= TDLJsonSchema.Create('{"type": "object", "patternProperties": {}}');
  try
    Assert.WillRaise(
      procedure
      begin
        Schema.Check('{}');
      end, EDLJsonSchema);
  finally
    Schema.Free;
  end;
end;

initialization
  TDUnitX.RegisterTestFixture(TV311JsonSchemaTest);

end.
