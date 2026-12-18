unit DLT.T170p.Decide167;

/// <summary>Twin of run_v167_decide.ps1: DECIDE-167 owner rulings of 2026-12-07. D1 public-writable-field is superseded by public-field (OFF by default, one field draws exactly one finding, a read-only property facade keeps the non-writable wording, `--rule public-writable-field` still runs); D2 local-field-prefix has no TField-typed-local exemption any more (a hand-written local FText: TField fires, an IDE published field qryItemsNAME: TStringField draws nothing).</summary>
/// <remarks>Same eight checks as the runner. `lint` runs on one scratch file with `--rules-dir` = the repo's rules folder; `rules --json` gives the default flag. Scratch folders come from TC4Fx. Category T170p.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v167_decide.ps1 twin.</summary>
  [TestFixture]
  [Category('T170p')]
  TDLT170pDecide167Test = class
  strict private
    FRec: TC4Rec;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure P2Decide167Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Classes,
  System.JSON,
  System.RegularExpressions,
  DLT.Paths,
  DLT.Engine,
  DLT.TwinKit;

const
  UPubSrc = 'unit UPub;'#13#10#13#10'interface'#13#10#13#10'type'#13#10'  TFoo = class'#13#10'  public'#13#10'    Writable: Integer;'#13#10'    FFacaded: Integer;'#13#10'    property Facaded: Integer read FFacaded;'#13#10'  end;'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10;
  ULfpSrc = 'unit ULfp;'#13#10#13#10'interface'#13#10#13#10'uses Data.DB;'#13#10#13#10'type'#13#10'  TFrmX = class'#13#10'  published'#13#10'    qryItemsNAME: TStringField;'#13#10'  end;'#13#10#13#10'procedure Run;'#13#10#13#10'implementation'#13#10#13#10'procedure Run;'#13#10'var'#13#10'  FText: TField;'#13#10'begin'#13#10'  FText:= nil;'#13#10'end;'#13#10#13#10'end.'#13#10;
  RuleLine = '\[(public-field|public-writable-field|local-field-prefix)\]|(public-field|public-writable-field|local-field-prefix):';

/// <summary>The output lines the runner's Lint() keeps: those naming one of the three rules.</summary>
function RuleLines(pFx: TC4Fx; const pFile: string; const pExtra: array of string): TArray<string>;
begin
  var Args: TArray<string>:= ['lint', pFx.P(pFile), '--rules-dir', TDLPaths.Repo('rules')];
  for var E: string in pExtra do
    Args:= Args + [E];
  var R: TDLRunResult:= TTwinKit.Eng(pFx, Args);
  Result:= nil;
  for var L: string in (R.StdOut + #10 + R.StdErr).Replace(#13, '').Split([#10]) do
    if TRegEx.IsMatch(L, RuleLine, [roIgnoreCase]) then
      Result:= Result + [L];
end;

function CountMatch(const pLines: TArray<string>; const pPattern: string): Integer;
begin
  Result:= 0;
  for var L: string in pLines do
    if TRegEx.IsMatch(L, pPattern, [roIgnoreCase]) then
      Inc(Result);
end;

procedure TDLT170pDecide167Test.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t170dec');
  try
    Fx.Put('UPub.pas', UPubSrc);
    Fx.Put('ULfp.pas', ULfpSrc);
    var Default: Boolean:= False;
    var Detail: string:= 'rule not found';
    var Js: TJSONValue:= TJSONObject.ParseJSONValue(TTwinKit.Eng(Fx, ['rules', '--json']).StdOut);
    try
      var Rs: TJSONValue:= nil;
      if Js <> nil then
        Rs:= Js.GetValue<TJSONValue>('rules', nil);
      if Rs is TJSONArray then
        for var R: TJSONValue in TJSONArray(Rs) do
          if R.GetValue<string>('id', '') = 'public-writable-field' then
          begin
            Default:= not R.GetValue<Boolean>('default_enabled', True);
            Detail:= 'default_enabled=' + R.GetValue<string>('default_enabled', '');
          end;
    finally
      Js.Free;
    end;
    FRec.Add('D1 public-writable-field default OFF', Default, Detail);
    var Hits: TArray<string>:= RuleLines(Fx, 'UPub.pas', []);
    FRec.Add('D1 default run: exactly 2 findings (one per field, public-field only)', Length(Hits) = 2, 'n=' + Length(Hits).ToString);
    FRec.Add('D1 no public-writable-field in the default run', CountMatch(Hits, 'public-writable-field') = 0);
    FRec.Add('D1 Writable field: writable wording', (CountMatch(Hits, 'Writable|writable field') >= 1) and (CountMatch(Hits, 'Public writable field') >= 1));
    FRec.Add('D1 control: facaded field keeps the non-writable wording', CountMatch(Hits, 'already fronts') = 1);
    FRec.Add('D1 --rule public-writable-field still runs', CountMatch(RuleLines(Fx, 'UPub.pas', ['--rule', 'public-writable-field']), 'public-writable-field') >= 1);
    var Lfp: TArray<string>:= RuleLines(Fx, 'ULfp.pas', ['--rule', 'local-field-prefix']);
    FRec.Add('D2 hand-written local FText: TField fires local-field-prefix', CountMatch(Lfp, 'FText') = 1);
    FRec.Add('D2 control: IDE published field qryItemsNAME draws nothing', CountMatch(Lfp, 'qryItemsNAME') = 0);
  finally
    Fx.Free;
  end;
end;

procedure TDLT170pDecide167Test.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT170pDecide167Test.P2Decide167Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('P2Decide167Check', ['D1 public-writable-field default OFF', 'D1 default run: exactly 2 findings (one per field, public-field only)', 'D1 no public-writable-field in the default run', 'D1 Writable field: writable wording', 'D1 control: facaded field keeps the non-writable wording', 'D1 --rule public-writable-field still runs', 'D2 hand-written local FText: TField fires local-field-prefix', 'D2 control: IDE published field qryItemsNAME draws nothing']);
  TDUnitX.RegisterTestFixture(TDLT170pDecide167Test);

end.
