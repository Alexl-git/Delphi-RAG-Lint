unit DLT.V314flow.UnusedFiles;

/// <summary>2.14 FLOW314. `drag-lint reconcile-project --unused-files` names the .pas files of a folder that no project
/// compiles, with the reason; files only included, files of other projects and unclear ones stand apart.</summary>
/// <remarks>RED on the base: the switch is unknown there. Each kind has a used file beside it that is not named. Nothing in
/// the folder may change. Category v314flow.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>The report of unused files.</summary>
  [TestFixture]
  [Category('v314flow')]
  TDLTV314flowUnusedFilesTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Writes the folder once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V314flowUnusedCheck(const pId: string);
  end;

implementation

uses
  System.Classes,
  System.IOUtils,
  System.JSON,
  System.StrUtils,
  System.SysUtils;

type
  TFileText = record
    Name: string;
    Text: string;
  end;

  { One file and where it must stand: '' = nowhere, it is used. }
  TPlace = record
    Name: string;
    Group: string;
    Reason: string;
    Detail: string; { a part of the detail }
  end;

const
  UNUSED = 'unused';
  INCLUDED = 'only_included';
  OTHERS = 'other_projects';
  UNCLEAR = 'not_clear';

  FILES: array[0..33] of TFileText = (
    (Name: 'tree\App\App.dproj'; Text: '<Project><PropertyGroup><MainSource>App.dpr</MainSource><DCC_UnitSearchPath>..\Common;$(SOMEWHERE)\lib</DCC_UnitSearchPath>' +
      '<DCC_Namespace>Team;System</DCC_Namespace></PropertyGroup><ItemGroup><DCCReference Include="uListedOnly.pas"/></ItemGroup></Project>'),
    (Name: 'tree\App\App.dpr'; Text: 'program App;'#13#10'uses'#13#10'  uMain in ''uMain.pas'','#13#10'  {$IFDEF WIN64}uTwice in ''x64\uTwice.pas''{$ELSE}uTwice in ''x86\uTwice.pas''{$ENDIF},'#13#10 +
      '  { uGone in ''uGone.pas'', }'#13#10'  { the unit uQuoted is no longer needed }'#13#10'  uPlain;'#13#10'begin'#13#10'end.'),
    (Name: 'tree\App\uMain.pas'; Text: 'unit uMain;'#13#10'interface'#13#10'uses uShared, Diagnostics, uNamed, uScoped, {$IFDEF NEVER} uCond, {$ENDIF} {$I units.inc} ;'#13#10 +
      'const'#13#10'  S = ''uses uQuoted;'';'#13#10'// uses uRemark;'#13#10'implementation'#13#10'{$I frag.pas}'#13#10'{$I bare}'#13#10'{$I+}'#13#10'end.'),
    (Name: 'tree\App\units.inc'; Text: 'uFromInc'),
    (Name: 'tree\App\uFromInc.pas'; Text: 'unit uFromInc; interface implementation end.'),
    (Name: 'tree\App\frag.pas'; Text: 'procedure Frag; begin end;'),
    (Name: 'tree\App\bare.pas'; Text: 'procedure Bare; begin end;'),
    (Name: 'tree\App\uCond.pas'; Text: 'unit uCond; interface implementation end.'),
    (Name: 'tree\App\uPlain.pas'; Text: 'unit uPlain; interface implementation end.'),
    (Name: 'tree\App\uListedOnly.pas'; Text: 'unit uListedOnly; interface implementation end.'),
    (Name: 'tree\App\Team.uScoped.pas'; Text: 'unit Team.uScoped; interface implementation end.'),
    (Name: 'tree\App\x64\uTwice.pas'; Text: 'unit uTwice; interface implementation end.'),
    (Name: 'tree\App\x86\uTwice.pas'; Text: 'unit uTwice; interface implementation end.'),
    (Name: 'tree\App\uGone.pas'; Text: 'unit uGone; interface implementation end.'),
    (Name: 'tree\App\uQuoted.pas'; Text: 'unit uQuoted; interface implementation end.'),
    (Name: 'tree\App\uRemark.pas'; Text: 'unit uRemark; interface implementation end.'),
    (Name: 'tree\App\uDead.pas'; Text: 'unit uDead; interface uses uDeadHelper, uShared; implementation end.'),
    (Name: 'tree\App\uDeadHelper.pas'; Text: 'unit uDeadHelper; interface implementation {$I deadfrag.pas} end.'),
    (Name: 'tree\App\deadfrag.pas'; Text: '{ nothing }'),
    (Name: 'tree\App\old\uMain.pas'; Text: 'unit uMain; interface implementation end.'),
    (Name: 'tree\App\__history\uHidden.pas'; Text: 'unit uHidden; interface implementation end.'),
    (Name: 'tree\Common\uShared.pas'; Text: 'unit uShared; interface implementation end.'),
    (Name: 'tree\Common\uToolOnly.pas'; Text: 'unit uToolOnly; interface implementation end.'),
    (Name: 'tree\Common\uOut.pas'; Text: 'unit uOut; interface uses uOutHelper; implementation end.'),
    (Name: 'tree\Common\uOutHelper.pas'; Text: 'unit uOutHelper; interface implementation end.'),
    (Name: 'tree\Tool\Tool.dpr'; Text: 'program Tool;'#13#10'uses uToolOnly in ''..\Common\uToolOnly.pas'';'#13#10'begin'#13#10'end.'),
    (Name: 'tree\Pack\Pack.dpk'; Text: 'package Pack;'#13#10'requires rtl;'#13#10'contains'#13#10'  uPacked in ''uPacked.pas'';'#13#10'end.'),
    (Name: 'tree\Pack\uPacked.pas'; Text: 'unit uPacked; interface implementation end.'),
    (Name: 'tree\Far\uNamed.pas'; Text: 'unit uNamed; interface uses uNamedHelper; implementation end.'),
    (Name: 'tree\Far\uNamedHelper.pas'; Text: 'unit uNamedHelper; interface implementation end.'),
    (Name: 'tree\Far\Diagnostics.pas'; Text: 'unit Diagnostics; interface implementation end.'),
    (Name: 'tree\Laz\Thing.lpi'; Text: '<CONFIG><Unit0><Filename Value="uLaz.pas"/></Unit0></CONFIG>'),
    (Name: 'tree\Laz\uLaz.pas'; Text: 'unit uLaz; interface implementation end.'),
    (Name: 'tree\Laz\Runner.pas'; Text: 'program Runner; begin end.'));

  PLACES: array[0..28] of TPlace = (
    (Name: 'App\uMain.pas'; Group: ''; Reason: ''; Detail: ''),
    (Name: 'App\uFromInc.pas'; Group: ''; Reason: ''; Detail: ''),
    (Name: 'App\uCond.pas'; Group: ''; Reason: ''; Detail: ''),
    (Name: 'App\uPlain.pas'; Group: ''; Reason: ''; Detail: ''),
    (Name: 'App\uListedOnly.pas'; Group: ''; Reason: ''; Detail: ''),
    (Name: 'App\Team.uScoped.pas'; Group: ''; Reason: ''; Detail: ''),
    (Name: 'App\x64\uTwice.pas'; Group: ''; Reason: ''; Detail: ''),
    (Name: 'App\x86\uTwice.pas'; Group: ''; Reason: ''; Detail: ''),
    (Name: 'App\__history\uHidden.pas'; Group: ''; Reason: ''; Detail: ''),
    (Name: 'Common\uShared.pas'; Group: ''; Reason: ''; Detail: ''),
    (Name: 'Common\uToolOnly.pas'; Group: ''; Reason: ''; Detail: ''),
    (Name: 'Pack\uPacked.pas'; Group: ''; Reason: ''; Detail: ''),
    (Name: 'App\uGone.pas'; Group: UNUSED; Reason: 'commented-out'; Detail: 'App\App.dpr'),
    (Name: 'App\uQuoted.pas'; Group: UNUSED; Reason: 'nobody'; Detail: 'no program, package or unit'),
    (Name: 'App\uRemark.pas'; Group: UNUSED; Reason: 'nobody'; Detail: ''),
    (Name: 'App\uDead.pas'; Group: UNUSED; Reason: 'nobody'; Detail: ''),
    (Name: 'App\uDeadHelper.pas'; Group: UNUSED; Reason: 'only-by-unused'; Detail: 'App\uDead.pas'),
    (Name: 'App\deadfrag.pas'; Group: UNUSED; Reason: 'only-by-unused'; Detail: 'App\uDeadHelper.pas'),
    (Name: 'App\old\uMain.pas'; Group: UNUSED; Reason: 'copy'; Detail: ': App\uMain.pas'),
    (Name: 'Far\Diagnostics.pas'; Group: UNUSED; Reason: 'copy'; Detail: 'System.Diagnostics.pas'),
    (Name: 'Common\uOut.pas'; Group: UNUSED; Reason: 'nobody'; Detail: ''),
    (Name: 'Common\uOutHelper.pas'; Group: UNUSED; Reason: 'only-by-unused'; Detail: 'Common\uOut.pas'),
    (Name: 'App\frag.pas'; Group: INCLUDED; Reason: 'include'; Detail: 'App\uMain.pas'),
    (Name: 'App\bare.pas'; Group: INCLUDED; Reason: 'include'; Detail: 'App\uMain.pas'),
    (Name: 'Far\uNamed.pas'; Group: UNCLEAR; Reason: 'path-unknown'; Detail: 'App\uMain.pas names uNamed'),
    (Name: 'Far\uNamedHelper.pas'; Group: UNCLEAR; Reason: 'path-unknown'; Detail: 'used by Far\uNamed.pas, which is not clear'),
    (Name: 'Laz\uLaz.pas'; Group: UNCLEAR; Reason: 'other-tool'; Detail: 'Laz\Thing.lpi'),
    (Name: 'Laz\Runner.pas'; Group: UNCLEAR; Reason: 'program-in-pas'; Detail: ''),
    (Name: 'nosuch.pas'; Group: ''; Reason: ''; Detail: ''));

  { the same folder, asked for App.dproj }
  OTHER_PLACES: array[0..3] of TPlace = (
    (Name: 'App\uMain.pas'; Group: ''; Reason: ''; Detail: ''),
    (Name: 'Common\uToolOnly.pas'; Group: OTHERS; Reason: 'other-project'; Detail: 'compiled by Tool\Tool.dpr'),
    (Name: 'Pack\uPacked.pas'; Group: OTHERS; Reason: 'other-project'; Detail: 'Pack\Pack.dpk'),
    (Name: 'App\uDead.pas'; Group: UNUSED; Reason: 'nobody'; Detail: ''));

  { with the index of a program outside the folder }
  INDEX_PLACES: array[0..2] of TPlace = (
    (Name: 'Common\uOut.pas'; Group: OTHERS; Reason: 'index'; Detail: 'outside\Other.dpr'),
    (Name: 'Common\uOutHelper.pas'; Group: OTHERS; Reason: 'index'; Detail: 'uOut.pas'),
    (Name: 'App\uDead.pas'; Group: UNUSED; Reason: 'nobody'; Detail: ''));

{ 'group|reason|detail' of a file in the JSON answer; '' when no group has it. }
function PlaceOf(const pOut, pName: string): string;
begin
  Result:= '';
  var Doc: TJSONValue:= TJSONObject.ParseJSONValue(pOut);
  if Doc = nil then Exit('no JSON: ' + Copy(pOut, 1, 400));
  try
    for var Group: string in [UNUSED, INCLUDED, OTHERS, UNCLEAR] do
      for var Row: TJSONValue in Doc.GetValue<TJSONArray>(Group) do
        if SameText(Row.GetValue<string>('relPath'), pName) then
          Result:= Result + Group + '|' + Row.GetValue<string>('reason') + '|' + Row.GetValue<string>('detail');
  finally
    Doc.Free;
  end;
end;

procedure TDLTV314flowUnusedFilesTest.SetupFixture;

  procedure Check(const pTag, pOut: string; const pPlaces: array of TPlace);
  begin
    for var L: TPlace in pPlaces do
    begin
      var Got: string:= PlaceOf(pOut, L.Name);
      FRec.Add(pTag + L.Name, if L.Group = '' then Got = '' else Got.StartsWith(L.Group + '|' + L.Reason + '|') and ((L.Detail = '') or ContainsText(Got, L.Detail)), Got);
    end;
  end;

  function Everything(const pFolder: string): string;
  begin
    Result:= '';
    for var F: string in TDirectory.GetFiles(pFolder, '*', TSearchOption.soAllDirectories) do Result:= Result + F + '=' + TFile.ReadAllText(F) + #10;
  end;

begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v314unused');
  try
    for var L: TFileText in FILES do Fx.Put(L.Name, L.Text);
    Fx.Put('outside\Other.dpr', 'program Other;'#13#10'uses uOut in ''..\tree\Common\uOut.pas'', uOutHelper in ''..\tree\Common\uOutHelper.pas'';'#13#10'begin'#13#10'end.');
    Fx.Put('empty\uAlone.pas', 'unit uAlone; interface implementation end.');
    var Tree: string:= Fx.P('tree');
    var Before: string:= Everything(Tree);
    var R: TC4Res:= Fx.Run(['reconcile-project', Tree, '--unused-files', '--json']);
    FRec.Add('exit_0', R.Code = 0, IntToStr(R.Code) + ' ' + Copy(R.Out, 1, 400));
    Check('folder ', R.Out, PLACES);
    R:= Fx.Run(['reconcile-project', Tree, '--project', Fx.P('tree\App\App.dproj'), '--unused-files', '--json']);
    Check('project ', R.Out, OTHER_PLACES);
    R:= Fx.Run(['reconcile-project', Fx.P('tree\App\App.dproj'), '--unused-files', '--json']);
    FRec.Add('project_alone', PlaceOf(R.Out, 'uDead.pas').StartsWith(UNUSED) and (PlaceOf(R.Out, 'uMain.pas') = ''), Copy(R.Out, 1, 600));
    var Db: string:= Fx.P('other.sqlite');
    R:= Fx.Run(['index', '--project', Fx.P('outside\Other.dpr'), '--db', Db, '--library-db', 'none']);
    FRec.Add('keep_index', R.Code = 0, R.Out);
    var Size: Int64:= TFile.GetSize(Db);
    R:= Fx.Run(['reconcile-project', Tree, '--unused-files', '--db', Db, '--json']);
    Check('index ', R.Out, INDEX_PLACES);
    FRec.Add('keep_index_size', TFile.GetSize(Db) = Size, '');
    R:= Fx.Run(['reconcile-project', Tree, '--unused-files']);
    FRec.Add('text', C4Rx(R.Out, 'UNUSED \(10\)') and C4Rx(R.Out, 'App\\uDead\.pas  \[nobody\]') and C4Rx(R.Out, 'NOT CLEAR \(4\)') and C4Rx(R.Out, 'Nothing was changed'), R.Out);
    R:= Fx.Run(['reconcile-project', Tree, '--unused-files', '--apply']);
    FRec.Add('no_apply', (R.Code = 2) and C4Rx(R.Out, 'never deletes'), R.Out);
    R:= Fx.Run(['reconcile-project', Fx.P('empty'), '--unused-files']);
    FRec.Add('no_project', (R.Code = 2) and C4Rx(R.Out, 'no \.dproj, \.dpr or \.dpk below'), R.Out);
    FRec.Add('keep_unchanged', Everything(Tree) = Before, 'a file of the folder changed');
  finally
    Fx.Free;
  end;
end;

procedure TDLTV314flowUnusedFilesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV314flowUnusedFilesTest.V314flowUnusedCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

function CheckIds: TArray<string>;
begin
  Result:= ['exit_0', 'project_alone', 'keep_index', 'keep_index_size', 'text', 'no_apply', 'no_project', 'keep_unchanged'];
  for var L: TPlace in PLACES do Result:= Result + ['folder ' + L.Name];
  for var L: TPlace in OTHER_PLACES do Result:= Result + ['project ' + L.Name];
  for var L: TPlace in INDEX_PLACES do Result:= Result + ['index ' + L.Name];
end;

initialization
  TC4Registry.Add('V314flowUnusedCheck', CheckIds);
  TDUnitX.RegisterTestFixture(TDLTV314flowUnusedFilesTest);

end.
