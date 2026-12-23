unit DLT.V240unusedshared24.SharedHost;

/// <summary>2.4 UNUSEDSHARED24 (controller ruling after UNUSEDPROOF24): an unused-unit-in-uses row whose HOST unit lies
/// outside the project's own folder tree (a shared root other projects compile) is 'possible' (reason shared-unit) when
/// the removed unit has an initialization / finalization section or class constructor, or that is unknown: removing
/// the entry can drop that unit from another project's link. A removed unit without any of them stays 'certain'. A host
/// inside the project folder is judged as before. The anchored 'stays linked' text names only what the unit really
/// links (a resource-only unit is not said to have an initialization).</summary>
/// <remarks>One scratch tree: sh\app\App.dpr is the project (its folder is the project folder), sh\common\ is the
/// shared root, sh\lib\ holds the used units. Indexed by the lane engine into a scratch DB; lint-all --json once. Controls
/// (json_parsed, the project-folder rows) keep every negative assertion from passing vacuously. Category
/// v240unusedshared24.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>Shared-folder host rule of unused-unit-in-uses.</summary>
  [TestFixture]
  [Category('v240unusedshared24')]
  TDLTV240unusedshared24SharedHostTest = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Writes the fixture, indexes it and lints it once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per check.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure V240unusedshared24Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.T3s1.Common,
  DLT.T4f.Common;

const
  RULE_UU = 'unused-unit-in-uses';
  CRLF = #13#10;
  MIN_ROWS = 8;  { 4 entries in each of the two hosts }

  IDS: array[0..7] of string = ('json_parsed', 'shared_own_init_possible', 'shared_anchored_init_possible',
    'shared_no_init_certain', 'shared_res_only_certain', 'res_only_text_no_init', 'app_own_init_certain',
    'app_anchored_init_certain');

type
  /// <summary>One unused-unit-in-uses row, as --json writes it.</summary>
  TUsRow = record
    FileName : string;
    Message  : string;
    Certainty: string;
  end;

/// <summary>Joins pLines with CRLF (fixture sources are 7-bit ASCII, CRLF).</summary>
function Src(const pLines: array of string): string;
begin
  Result:= string.Join(CRLF, pLines) + CRLF;
end;

/// <summary>The unused-unit-in-uses rows of a lint --json document (a bare array); pOk False when it does not parse.</summary>
function ParseRows(const pJson: string; out pOk: Boolean): TArray<TUsRow>;
begin
  Result:= nil;
  pOk:= False;
  var V: TJSONValue:= TJSONObject.ParseJSONValue(pJson);
  if not Assigned(V) then
  begin
    Exit;
  end;
  try
    if V is not TJSONArray then
    begin
      Exit;
    end;
    pOk:= True;
    for var E: TJSONValue in TJSONArray(V) do  // dl:ok unsafe-typecast-without-is@699c -- REVIEWED 2026-12-23: guarded by the 'V is not TJSONArray -> Exit' just above
    begin
      if (E is TJSONObject) and SameStr(TJSONObject(E).GetValue<string>('rule', ''), RULE_UU) then
      begin
        var R: TUsRow:= Default(TUsRow);
        R.FileName := TPath.GetFileName(TJSONObject(E).GetValue<string>('file_path', ''));
        R.Message  := TJSONObject(E).GetValue<string>('message', '');
        R.Certainty:= TJSONObject(E).GetValue<string>('certainty', '');
        Result:= Result + [R];
      end;
    end;
  finally
    V.Free;
  end;
end;

/// <summary>The row in pFile whose message quotes unit pUnit; pFound False when there is none.</summary>
function RowOf(const pRows: TArray<TUsRow>; const pFile, pUnit: string; out pFound: Boolean): TUsRow;
begin
  Result:= Default(TUsRow);
  pFound:= False;
  for var R: TUsRow in pRows do
  begin
    if SameText(R.FileName, pFile) and R.Message.Contains('''' + pUnit + '''') then
    begin
      pFound:= True;
      Exit(R);
    end;
  end;
end;

/// <summary>True when the row exists, is 'possible' and names reason code pCode.</summary>
function IsPossible(const pRows: TArray<TUsRow>; const pFile, pUnit, pCode: string): Boolean;
var
  Found: Boolean;
begin
  var R: TUsRow:= RowOf(pRows, pFile, pUnit, Found);
  Result:= Found and SameStr(R.Certainty, 'possible') and R.Message.Contains(pCode + ':');
end;

/// <summary>True when the row exists, is 'certain' and carries no POSSIBLE text.</summary>
function IsCertain(const pRows: TArray<TUsRow>; const pFile, pUnit: string): Boolean;
var
  Found: Boolean;
begin
  var R: TUsRow:= RowOf(pRows, pFile, pUnit, Found);
  Result:= Found and SameStr(R.Certainty, 'certain') and not R.Message.Contains('POSSIBLE');
end;

procedure TDLTV240unusedshared24SharedHostTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('v240unusedshared24');
  try
    { the project: its folder sh\app is the project's own folder tree }
    Fx.Put('sh\app\App.dpr', Src(['program App;', '', 'uses', '  uAppHost in ''uAppHost.pas'',',
      '  uUsers in ''uUsers.pas'',', '  uShHost in ''..\common\uShHost.pas'';', '', 'begin', 'end.']));
    { the sink an effect lands in }
    Fx.Put('sh\lib\uSinkS.pas', Src(['unit uSinkS;', '', 'interface', '', 'procedure RegisterClass(const pName: string);',
      '', 'implementation', '', 'procedure RegisterClass(const pName: string);', 'begin', 'end;', '', 'end.']));
    { init touching only its own variable: certain in the project folder, possible in a shared host }
    Fx.Put('sh\lib\uInitOwnS.pas', Src(['unit uInitOwnS;', '', 'interface', '', 'var', '  GOwnFlag: Boolean;', '',
      'procedure InitOwnExport;', '', 'implementation', '', 'procedure InitOwnExport;', 'begin', 'end;', '',
      'initialization', '  GOwnFlag := True;', '', 'end.']));
    { a registration in its initialization, anchored through uUsers: certain in the project folder, possible shared }
    Fx.Put('sh\lib\uRegAnchS.pas', Src(['unit uRegAnchS;', '', 'interface', '', 'procedure RegAnchSExport;', '',
      'implementation', '', 'uses', '  uSinkS;', '', 'procedure RegAnchSExport;', 'begin', 'end;', '', 'initialization',
      '  RegisterClass(''TBaz'');', '', 'end.']));
    { a resource only, no initialization (the Vcl.FileCtrl shape), anchored through uUsers }
    Fx.Put('sh\lib\uResS.pas', Src(['unit uResS;', '', 'interface', '', 'procedure ResSExport;', '', 'implementation',
      '', '{$R uResS.res}', '', 'procedure ResSExport;', 'begin', 'end;', '', 'end.']));
    { nothing at all: certain everywhere }
    Fx.Put('sh\lib\uPlainS.pas', Src(['unit uPlainS;', '', 'interface', '', 'procedure PlainSExport;', '',
      'implementation', '', 'procedure PlainSExport;', 'begin', 'end;', '', 'end.']));
    Fx.Put('sh\app\uUsers.pas', Src(['unit uUsers;', '', 'interface', '', 'procedure UsersRun;', '', 'implementation',
      '', 'uses', '  uRegAnchS, uResS;', '', 'procedure UsersRun;', 'begin', '  RegAnchSExport;', '  ResSExport;',
      'end;', '', 'end.']));
    { the hosts: same uses list, one in the project folder, one in the shared root; one entry per line }
    Fx.Put('sh\app\uAppHost.pas', Src(['unit uAppHost;', '', 'interface', '', 'uses', '  uInitOwnS,', '  uRegAnchS,',
      '  uResS,', '  uPlainS;', '', 'procedure AppHostRun;', '', 'implementation', '', 'procedure AppHostRun;', 'begin',
      'end;', '', 'end.']));
    Fx.Put('sh\common\uShHost.pas', Src(['unit uShHost;', '', 'interface', '', 'uses', '  uInitOwnS,', '  uRegAnchS,',
      '  uResS,', '  uPlainS;', '', 'procedure ShHostRun;', '', 'implementation', '', 'procedure ShHostRun;', 'begin',
      'end;', '', 'end.']));

    var Db: string:= Fx.P('sh.sqlite');
    TT3.Go(Fx, ['index', Fx.P('sh'), '--db', TT4fDb.Guard(Db)]);
    var Ok: Boolean;
    var Rows: TArray<TUsRow>:= ParseRows(TT3.Go(Fx, ['lint-all', '--db', TT4fDb.Guard(Db), '--rule', RULE_UU,
      '--json']).StdOut, Ok);
    var Found: Boolean;
    FRec.Add('json_parsed', Ok and (Length(Rows) >= MIN_ROWS), Format('ok=%s rows=%d', [BoolToStr(Ok, True), Length(Rows)]));
    FRec.Add('shared_own_init_possible', IsPossible(Rows, 'uShHost.pas', 'uInitOwnS', 'shared-unit'),
      RowOf(Rows, 'uShHost.pas', 'uInitOwnS', Found).Message);
    FRec.Add('shared_anchored_init_possible', IsPossible(Rows, 'uShHost.pas', 'uRegAnchS', 'shared-unit'),
      RowOf(Rows, 'uShHost.pas', 'uRegAnchS', Found).Message);
    FRec.Add('shared_no_init_certain', IsCertain(Rows, 'uShHost.pas', 'uPlainS'),
      RowOf(Rows, 'uShHost.pas', 'uPlainS', Found).Message);
    FRec.Add('shared_res_only_certain', IsCertain(Rows, 'uShHost.pas', 'uResS'),
      RowOf(Rows, 'uShHost.pas', 'uResS', Found).Message);
    var ResMsg: string:= RowOf(Rows, 'uAppHost.pas', 'uResS', Found).Message;
    FRec.Add('res_only_text_no_init', Found and ResMsg.Contains('stays linked') and ResMsg.Contains('resources') and
      not ResMsg.Contains('initialization') and not ResMsg.Contains('registrations'), ResMsg);
    FRec.Add('app_own_init_certain', IsCertain(Rows, 'uAppHost.pas', 'uInitOwnS'),
      RowOf(Rows, 'uAppHost.pas', 'uInitOwnS', Found).Message);
    FRec.Add('app_anchored_init_certain', IsCertain(Rows, 'uAppHost.pas', 'uRegAnchS'),
      RowOf(Rows, 'uAppHost.pas', 'uRegAnchS', Found).Message);
  finally
    Fx.Free;
  end;
end;

procedure TDLTV240unusedshared24SharedHostTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLTV240unusedshared24SharedHostTest.V240unusedshared24Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('V240unusedshared24Check', IDS);
  TDUnitX.RegisterTestFixture(TDLTV240unusedshared24SharedHostTest);

end.
