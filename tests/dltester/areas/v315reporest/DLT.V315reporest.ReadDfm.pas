unit DLT.V315reporest.ReadDfm;

/// <summary>2.15: a form `repo read-dfm` cannot read is named, the others are read, and the exit code says so.</summary>

interface

uses
  DUnitX.TestFramework,
  DLT.V315reporest.Base;

type
  /// <summary>read-dfm over a list with a file that is no form.</summary>
  [TestFixture]
  [Category('v315reporest')]
  TDLV315ReadDfmTest = class(TDLV315RestBase)
  public
    /// <summary>The bad file is named, the form after it is applied, exit code 1.</summary>
    [Test] procedure BadFormDoesNotStopTheRead;
    /// <summary>--json lists the bad file under `unreadable`.</summary>
    [Test] procedure JsonListsTheBadForm;
    /// <summary>No form readable: exit code 1, the file is named, nothing is applied.</summary>
    [Test] procedure OnlyBadForms;
  end;

implementation

uses
  System.SysUtils,
  DLT.Engine;

const
  CAPTION_OF_COLOR = 'SELECT COALESCE("DISPLAY_LABEL", '''') FROM "DL_FIELDS_INFO" WHERE "TABLE_NAME" = ''PARTS'' ' +
    'AND "FIELD_NAME" = ''SHAPE''';

procedure TDLV315ReadDfmTest.BadFormDoesNotStopTheRead;
var
  VR: TDLRunResult;
begin
  VR := RunRepo(['read-dfm', '--dfm', 'uBad.dfm;uRest.dfm;uLabels.dfm', '--direction', 'dfm-to-repo', '--apply']);
  Assert.AreEqual<Integer>(1, VR.ExitCode, VR.Both);
  Assert.Contains(VR.Both, 'not read');
  Assert.Contains(VR.Both, 'uBad.dfm');
  Assert.Contains(VR.Both, 'PARTS|SHAPE DISPLAY_LABEL');
end;

procedure TDLV315ReadDfmTest.JsonListsTheBadForm;
var
  VR: TDLRunResult;
begin
  VR := RunRepo(['read-dfm', '--dfm', 'uBad.dfm;uRest.dfm', '--direction', 'dfm-to-repo', '--json']);
  Assert.AreEqual<Integer>(1, VR.ExitCode, VR.Both);
  Assert.Contains(VR.Both, '"unreadable":["uBad.dfm');
  Assert.Contains(VR.Both, '"datasets"');
end;

procedure TDLV315ReadDfmTest.OnlyBadForms;
var
  VR: TDLRunResult;
begin
  VR := RunRepo(['read-dfm', '--dfm', 'uBad.dfm', '--direction', 'dfm-to-repo', '--apply']);
  Assert.AreEqual<Integer>(1, VR.ExitCode, VR.Both);
  Assert.Contains(VR.Both, 'uBad.dfm');
  Assert.AreEqual('', Scalar(CAPTION_OF_COLOR));
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV315ReadDfmTest);

end.
