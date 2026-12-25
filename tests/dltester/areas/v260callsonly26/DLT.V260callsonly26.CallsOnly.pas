unit DLT.V260callsonly26.CallsOnly;

/// <summary>2.6 CALLSONLY26. `query find-callers` accepted --calls-only and ignored it. With the flag it lists calls
/// only: no `[address]` row, no `[callback]` row under --resolved, no .dfm binding (event handler or component). A real
/// call stays; without the flag the answer keeps every row.</summary>
/// <remarks>RED on the base: every `flag_` row. Controls: every `keep_` and `noflag_` row. Category v260callsonly26.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>find-callers --calls-only.</summary>
  [TestFixture]
  [Category('v260callsonly26')]
  TDLTV260callsonly26CallsOnlyTest = class
  strict private
    FRec: TC4Rec;
    procedure CheckPlain(const pFx: TC4Fx);
    procedure CheckResolved(const pFx: TC4Fx);
    procedure CheckDfm(const pFx: TC4Fx);
  public
    /// <summary>Indexes the fixture once and records every check.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V260callsonly26Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions;

const
  OUT_HEAD = 2500; { characters of an engine output shown in a failure message }
  SITES_SRC: array[0..34] of string = (
      'unit uSites;',
      '',
      'interface',
      '',
      'procedure Handler;',
      'procedure OnlyTaken;',
      'procedure Sites;',
      '',
      'implementation',
      '',
      'type',
      '  TPlainProc = procedure;',
      '',
      'procedure Handler;',
      'begin',
      'end;',
      '',
      'procedure OnlyTaken;',
      'begin',
      'end;',
      '',
      'procedure Sites;',
      'var',
      '  P: TPlainProc;',
      '  Q: TPlainProc;',
      'begin',
      '  P:= Handler;',
      '  Q:= @Handler;',
      '  Handler;',
      '  P:= OnlyTaken;',
      '  P;',
      '  Q;',
      'end;',
      '',
      'end.');
  FORM_SRC: array[0..25] of string = (
      'unit uForm;',
      '',
      'interface',
      '',
      'type',
      '  TForm1 = class(TForm)',
      '    qry1: TDataSet;',
      '    DataSource1: TDataSource;',
      '    Button1: TButton;',
      '    procedure Button1Click(Sender: TObject);',
      '    procedure Other;',
      '  end;',
      '',
      'implementation',
      '',
      '{$R *.dfm}',
      '',
      'procedure TForm1.Button1Click(Sender: TObject);',
      'begin',
      'end;',
      '',
      'procedure TForm1.Other;',
      'begin',
      '  Button1Click(nil);',
      'end;',
      'end.');
  DFM_SRC: array[0..9] of string = (
      'object Form1: TForm1',
      '  object qry1: TDataSet',
      '  end',
      '  object DataSource1: TDataSource',
      '    DataSet = qry1',
      '  end',
      '  object Button1: TButton',
      '    OnClick = Button1Click',
      '  end',
      'end');

procedure TDLTV260callsonly26CallsOnlyTest.CheckPlain(const pFx: TC4Fx);
begin
  var Db: string:= pFx.P('a.sqlite');
  var All: string:= pFx.Run(['query', 'find-callers', '--name', 'Handler', '--db', Db]).Out;
  FRec.Add('noflag_text', All.Contains('3 caller(s)') and All.Contains(', address sites, not calls: 2')
    and TRegEx.IsMatch(All, 'uSites\.pas:27:\d+  Handler  \[address\]'), Copy(All, 1, OUT_HEAD));
  var Text: string:= pFx.Run(['query', 'find-callers', '--name', 'Handler', '--db', Db, '--calls-only']).Out;
  FRec.Add('flag_text_address_gone', (not Text.Contains('[address]')) and (not Text.Contains('address sites'))
    and Text.Contains('1 caller(s)'), Copy(Text, 1, OUT_HEAD));
  FRec.Add('keep_text_call', TRegEx.IsMatch(Text, 'uSites\.pas:29:\d+  Handler'), Copy(Text, 1, OUT_HEAD));
  var Json: string:= pFx.Run(['query', 'find-callers', '--name', 'Handler', '--db', Db, '--calls-only', '--json']).Out;
  FRec.Add('flag_json', (TRegEx.Matches(Json, '"start_line":').Count = 1) and Json.Contains('"start_line": 29')
    and not Json.Contains('"edge"'), Copy(Json, 1, OUT_HEAD));
  var Qn: string:= pFx.Run(['query', 'find-callers', '--qname', 'uSites.Handler', '--db', Db, '--calls-only']).Out;
  FRec.Add('flag_qname', Qn.Contains('1 callers') and not Qn.Contains('[callback]'), Copy(Qn, 1, OUT_HEAD));
  var Only: TC4Res:= pFx.Run(['query', 'find-callers', '--name', 'OnlyTaken', '--db', Db, '--calls-only']);
  FRec.Add('flag_address_only_is_empty', (Only.Code = 1) and Only.Out.Contains('0 caller(s)'),
    'exit=' + IntToStr(Only.Code) + ' ' + Copy(Only.Out, 1, OUT_HEAD));
end;

procedure TDLTV260callsonly26CallsOnlyTest.CheckResolved(const pFx: TC4Fx);
begin
  var Db: string:= pFx.P('a.sqlite');
  var All: string:= pFx.Run(['query', 'find-callers', '--name', 'Handler', '--db', Db, '--resolved']).Out;
  FRec.Add('noflag_resolved', TRegEx.Matches(All, '\[callback\]  \[address\]').Count = 2, Copy(All, 1, OUT_HEAD));
  var Text: string:= pFx.Run(['query', 'find-callers', '--name', 'Handler', '--db', Db, '--resolved', '--calls-only']).Out;
  FRec.Add('flag_resolved_address_gone', (not Text.Contains('[callback]')) and Text.Contains('1 callers'), Copy(Text, 1, OUT_HEAD));
  FRec.Add('keep_resolved_call', Text.Contains('uSites.pas:29)  [certain]'), Copy(Text, 1, OUT_HEAD));
  var Json: string:= pFx.Run(['query', 'find-callers', '--name', 'Handler', '--db', Db, '--resolved', '--calls-only', '--json']).Out;
  FRec.Add('flag_resolved_json', (TRegEx.Matches(Json, '"caller_qname":').Count = 1) and Json.Contains('"line": 29'),
    Copy(Json, 1, OUT_HEAD));
end;

procedure TDLTV260callsonly26CallsOnlyTest.CheckDfm(const pFx: TC4Fx);
begin
  var Db: string:= pFx.P('a.sqlite');
  var All: string:= pFx.Run(['query', 'find-callers', '--name', 'Button1Click', '--db', Db]).Out;
  FRec.Add('noflag_dfm_event', All.Contains('uForm.dfm:8:'), Copy(All, 1, OUT_HEAD));
  var Text: string:= pFx.Run(['query', 'find-callers', '--name', 'Button1Click', '--db', Db, '--calls-only']).Out;
  FRec.Add('flag_dfm_event_gone', not Text.Contains('uForm.dfm'), Copy(Text, 1, OUT_HEAD));
  FRec.Add('keep_dfm_form_call', Text.Contains('uForm.pas:24:') and Text.Contains('1 caller(s)'), Copy(Text, 1, OUT_HEAD));
  var Comp: string:= pFx.Run(['query', 'find-callers', '--name', 'qry1', '--db', Db]).Out;
  FRec.Add('noflag_dfm_component', Comp.Contains('dfm bindings: 1'), Copy(Comp, 1, OUT_HEAD));
  var CompFlag: string:= pFx.Run(['query', 'find-callers', '--name', 'qry1', '--db', Db, '--calls-only']).Out;
  FRec.Add('flag_dfm_component_gone', not CompFlag.Contains('dfm bindings'), Copy(CompFlag, 1, OUT_HEAD));
  var CompRes: string:= pFx.Run(['query', 'find-callers', '--name', 'qry1', '--db', Db, '--resolved', '--calls-only']).Out;
  FRec.Add('flag_dfm_component_resolved', not CompRes.Contains('dfm bindings'), Copy(CompRes, 1, OUT_HEAD));
end;

procedure TDLTV260callsonly26CallsOnlyTest.SetupFixture;  // dl:ok duplicate-code@688a -- REVIEWED 2026-12-24 SELFLZ26: fixture set-up of one test area; areas share no code but the common units
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v260callsonly26');
  try
    Fx.Put('src\uSites.pas', string.Join(#10, SITES_SRC) + #10);
    Fx.Put('src\uForm.pas', string.Join(#10, FORM_SRC) + #10);
    Fx.Put('src\uForm.dfm', string.Join(#10, DFM_SRC) + #10);
    var R: TC4Res:= Fx.Run(['index', Fx.P('src'), '--db', Fx.P('a.sqlite'), '--library-db', 'none']);
    FRec.Add('index', R.Code = 0, 'exit=' + IntToStr(R.Code) + ' ' + R.Out);
    CheckPlain(Fx);
    CheckResolved(Fx);
    CheckDfm(Fx);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV260callsonly26CallsOnlyTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV260callsonly26CallsOnlyTest.V260callsonly26Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V260callsonly26Check', ['index', 'noflag_text', 'flag_text_address_gone', 'keep_text_call', 'flag_json',
    'flag_qname', 'flag_address_only_is_empty', 'noflag_resolved', 'flag_resolved_address_gone', 'keep_resolved_call',
    'flag_resolved_json', 'noflag_dfm_event', 'flag_dfm_event_gone', 'keep_dfm_form_call', 'noflag_dfm_component',
    'flag_dfm_component_gone', 'flag_dfm_component_resolved']);
  TDUnitX.RegisterTestFixture(TDLTV260callsonly26CallsOnlyTest);

end.
