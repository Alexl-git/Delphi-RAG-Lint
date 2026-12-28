unit DLT.V311orm.BaseUnits;

/// <summary>2.11 lane ORM311: gen-orm finds a base unit outside the folders of the run through the index and checks it.</summary>
/// <remarks>Category v311orm.</remarks>

interface

uses
  DUnitX.TestFramework, DLT.V311orm.Common;

type
  /// <summary>The base units in a folder that has nothing to do with the folders of the run.</summary>
  [TestFixture]
  [Category('v311orm')]
  TDLV311OrmBaseUnits = class
  strict private
    FRig: TOrmRig;
    function Generated(const pDir: string; const pExtra: TArray<string>; pExitCode: Integer): string;
    procedure IndexBase;
  public
    /// <summary>A repository, the base units in the folder shared\base, and an index of the program that lists them.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes the scratch folder.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Without the index the run says that it did not check the base units. With it, it says nothing, for they fit.</summary>
    [Test] procedure FoundThroughTheIndex;
    /// <summary>A base interface without the binary form, known to the index only, stops the run, and the message names its file.</summary>
    [Test] procedure OldBaseIsRefused;
    /// <summary>A file the index has and the disk has not is no base unit that was checked.</summary>
    [Test] procedure MissingFileIsNamed;
  end;

implementation

uses
  System.SysUtils, System.IOUtils, System.RegularExpressions, DLT.Process, DLT.T3s1.Common;

const
  REPO = 'b.dlrepo';
  BASE_DIR = 'shared\base';
  BASE_FILE = BASE_DIR + '\uMicObjectBase.PAS';
  INTERFACE_FILE = BASE_DIR + '\IuMicObject.PAS';
  INDEX_FILE = 'base.sqlite';
  UNCHECKED = 'unchecked_base_units';

procedure TDLV311OrmBaseUnits.Setup;
begin
  FRig:= TOrmRig.Create('v311base');
  FRig.NewRepository(REPO, 'names.sql');
  FRig.Generate(REPO, BASE_DIR);
  { only the base units stay }
  for var FileName: string in TDirectory.GetFiles(FRig.Fx.P(BASE_DIR)) do
    if not TPath.GetFileName(FileName).StartsWith('uMic') and not TPath.GetFileName(FileName).StartsWith('IuMic') then
      TFile.Delete(FileName);
end;

procedure TDLV311OrmBaseUnits.TearDown;
begin
  FreeAndNil(FRig);
end;

procedure TDLV311OrmBaseUnits.IndexBase;
begin
  FRig.Fx.Put('Base.dpr', 'program Base;'#13#10#13#10'uses'#13#10'  uMicObjectBase in ''shared\base\uMicObjectBase.PAS'','#13#10 +
    '  IuMicObject in ''shared\base\IuMicObject.PAS'';'#13#10#13#10'begin'#13#10'end.'#13#10);
  var R: TDLProcResult:= TT3.Go(FRig.Fx, ['index', '--project', FRig.Fx.P('Base.dpr'), '--db', FRig.Fx.P(INDEX_FILE), '--library-db', 'none']);
  Assert.AreEqual(0, R.ExitCode, Copy(R.Both, 1, SHOWN_LEN));
end;

{ gen-orm without base units of its own into a new folder }
function TDLV311OrmBaseUnits.Generated(const pDir: string; const pExtra: TArray<string>; pExitCode: Integer): string;
begin
  TDirectory.CreateDirectory(FRig.Fx.P(pDir));
  Result:= FRig.Verb(REPO, ['gen-orm', '--code-dir', FRig.Fx.P(pDir), '--base-units', 'off', '--no-manifest', '--json'] + pExtra, pExitCode).Both;
end;

procedure TDLV311OrmBaseUnits.FoundThroughTheIndex;
begin
  IndexBase;
  Assert.Contains(Generated('one\orm', [], 0), UNCHECKED, 'control: without the index');
  Assert.DoesNotContain(Generated('two\orm', ['--db', FRig.Fx.P(INDEX_FILE), '--library-db', 'none'], 0), UNCHECKED);
end;

procedure TDLV311OrmBaseUnits.OldBaseIsRefused;
begin
  { what the interface was before the binary form }
  var Text: string:= TRegEx.Replace(FRig.Fx.Text(INTERFACE_FILE), '(?m)^.*\bfunction (?:WriteTo|ReadFrom)\b.*\r\n', '');
  Assert.AreNotEqual(Text, FRig.Fx.Text(INTERFACE_FILE), 'the interface has them');
  TFile.WriteAllText(FRig.Fx.P(INTERFACE_FILE), Text, TEncoding.ASCII);
  IndexBase;
  var Output: string:= Generated('old\orm', ['--db', FRig.Fx.P(INDEX_FILE), '--library-db', 'none', '--apply'], 1);
  Assert.Contains(Output, 'IuMicObject.PAS', True);
  Assert.AreEqual(0, Integer(Length(TDirectory.GetFiles(FRig.Fx.P('old\orm')))), 'nothing is written');
end;

procedure TDLV311OrmBaseUnits.MissingFileIsNamed;
begin
  IndexBase;
  TFile.Delete(FRig.Fx.P(BASE_FILE));
  Assert.Contains(Generated('gone\orm', ['--db', FRig.Fx.P(INDEX_FILE), '--library-db', 'none'], 0), UNCHECKED);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV311OrmBaseUnits);

end.
