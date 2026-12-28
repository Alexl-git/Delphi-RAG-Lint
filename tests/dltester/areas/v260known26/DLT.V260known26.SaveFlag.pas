unit DLT.V260known26.SaveFlag;

/// <summary>KNOWN26 item 4: --save on a verb that does not take it is refused (exit 3) and the message names the verbs that do.</summary>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>--save over the CLI verbs.</summary>
  [TestFixture]
  [Category('v260known26')]
  TDLTV260SaveFlagTest = class
  public
    /// <summary>A verb without --save: exit 3 and the message.</summary>
    /// <param name="pVerb">The verb and its arguments.</param>
    [TestCase('Query', 'query --name X')]
    [TestCase('RepoGenOrmTests', 'repo gen-orm-tests')]
    [TestCase('Rules', 'rules')]
    procedure Refused(const pVerb: string);
    /// <summary>Control: the verbs that take --save do not refuse the switch.</summary>
    /// <param name="pVerb">The verb and its arguments.</param>
    [TestCase('Compare', 'compare')]
    [TestCase('Metrics', 'metrics')]
    [TestCase('RepoDdl', 'repo ddl')]
    [TestCase('RepoGenOrm', 'repo gen-orm')]
    [TestCase('RepoUpdateOrm', 'repo update-orm')]
    [TestCase('RepoGenDataService', 'repo gen-dataservice')]
    procedure Taken(const pVerb: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.WorkDir,
  DLT.V260known26.Common;

const
  EXIT_UNKNOWN_FLAG = 3;
  TAKERS = 'only compare, metrics, repo ddl, repo gen-orm, repo update-orm and repo gen-dataservice take it';

procedure TDLTV260SaveFlagTest.Refused(const pVerb: string);
begin
  var Args: TArray<string>:= pVerb.Split([' ']);
  Assert.Contains(EngineExits(EXIT_UNKNOWN_FLAG, TDLWorkDir.New('v260ksave'), Args + ['--save']).StdErr, 'unknown option --save for ' + Args[0] + ' (' + TAKERS);
end;

procedure TDLTV260SaveFlagTest.Taken(const pVerb: string);
begin
  var Args: TArray<string>:= pVerb.Split([' ']);
  Assert.DoesNotContain(RunEngine(TDLWorkDir.New('v260ksave'), Args + ['--save']).Both, 'unknown option');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV260SaveFlagTest);

end.