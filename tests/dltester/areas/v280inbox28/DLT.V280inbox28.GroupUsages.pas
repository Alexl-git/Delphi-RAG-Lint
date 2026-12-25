unit DLT.V280inbox28.GroupUsages;

/// <summary>usages over a project group says when an index of it was never completed, as find-callers --group does.</summary>
/// <remarks>Category v280inbox28.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Two small projects in one group file.</summary>
  [TestFixture]
  [Category('v280inbox28')]
  TDLTV280GroupUsagesTest = class
  strict private
    FFx: TC4Fx;
    procedure AddProject(const pName: string);
    function Usages(const pMore: TArray<string>): string;
  public
    /// <summary>Writes and indexes both projects.</summary>
    [Setup] procedure Setup;
    /// <summary>Deletes them.</summary>
    [TearDown] procedure TearDown;
    /// <summary>Control: two complete indexes give no note.</summary>
    [Test] procedure ControlCompleteGroupSaysNothing;
    /// <summary>An index without the stamp of a complete run is named, on the console and in the JSON document that editors read.</summary>
    [Test] procedure UnfinishedIndexIsNamed;
  end;

implementation

uses
  System.SysUtils,
  DLT.T4fs1.Sqlite;

const
  GROUP_FILE = 'Both.groupproj';
  MARK = 'Two: UNFINISHED: no index run has ever completed it';

procedure TDLTV280GroupUsagesTest.AddProject(const pName: string);
begin
  FFx.Put(pName + '\u' + pName + '.pas', 'unit u' + pName + ';'#13#10'interface'#13#10'procedure Shared;'#13#10'implementation'#13#10 +
    'procedure Shared;'#13#10'begin'#13#10'end;'#13#10'end.'#13#10);
  FFx.Put(pName + '\' + pName + '.dpr', 'program ' + pName + ';'#13#10'uses'#13#10'  u' + pName + ' in ''u' + pName + '.pas'';'#13#10 +
    'begin'#13#10'  Shared;'#13#10'end.'#13#10);
  FFx.Put(pName + '\' + pName + '.dproj', '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><PropertyGroup><MainSource>' + pName +
    '.dpr</MainSource></PropertyGroup><ItemGroup><DCCReference Include="u' + pName + '.pas"/></ItemGroup></Project>');
  var R: TC4Res := FFx.Run(['index', '--project', FFx.P(pName + '\' + pName + '.dproj'), '--db', FFx.P(pName + '\_D-RAG\' + pName + '.sqlite'),
    '--library-db', 'none']);
  Assert.AreEqual(0, R.Code, R.Out);
end;

procedure TDLTV280GroupUsagesTest.Setup;
begin
  FFx := TC4Fx.Create('v280inbox28g');
  AddProject('One');
  AddProject('Two');
  FFx.Put(GROUP_FILE, '<Project xmlns="http://schemas.microsoft.com/developer/msbuild/2003"><ItemGroup><Projects Include="One\One.dproj"/>' +
    '<Projects Include="Two\Two.dproj"/></ItemGroup></Project>');
end;

procedure TDLTV280GroupUsagesTest.TearDown;
begin
  FreeAndNil(FFx);
end;

function TDLTV280GroupUsagesTest.Usages(const pMore: TArray<string>): string;
begin
  var Args: TArray<string> := ['usages', '--name', 'Shared', '--scope', 'group', '--group', FFx.P(GROUP_FILE), '--db', FFx.P('One\_D-RAG\One.sqlite')];
  Args := Args + pMore;
  Result := FFx.Run(Args).Out;
end;

procedure TDLTV280GroupUsagesTest.ControlCompleteGroupSaysNothing;
begin
  var Text: string := Usages([]);
  Assert.Contains(Text, 'declarations: 2', 'the group answers from both');
  Assert.Contains(Usages(['--json']), 'uTwo.pas');
  Assert.IsFalse(Text.Contains('UNFINISHED'), Text);
end;

procedure TDLTV280GroupUsagesTest.UnfinishedIndexIsNamed;
begin
  TT4fSqlite.Exec(FFx.P('Two\_D-RAG\Two.sqlite'), 'DELETE FROM schema_meta WHERE key = ''indexer_fingerprint''');
  Assert.Contains(Usages([]), MARK);
  Assert.Contains(Usages(['--json']), '"scope_note": "' + MARK);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLTV280GroupUsagesTest);

end.