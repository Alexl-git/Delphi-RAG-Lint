unit DLT.T4fs12.PasUsesWithMembers;

/// <summary>Twin of run_pas_uses_with_members.ps1 (DTEST4F slice 12, 1.68/1.69, under the parity gate): the convert-apply pas_uses[] report of a member reached through a `with` block (W1 call, W2 begin..end call, W3 assignment, each beside the plain site) and the classification of a member an RTL ancestor declares (R1 project DB only: member-not-found with an EMPTY kind; L1 with the platform library as a second --db: same-name / property / System.Classes).</summary>
/// <remarks>Twin of run_pas_uses_with_members.ps1, check for check (8 labels, loop-free): V the fixture PROJECT index, S0 the dry run, C1 / W1 / W2 / W3 / R1 on the project DB, L1 with the library. The runner SKIPs L1 without -LibDb; the twin SKIPs it when the platform library DB is absent and otherwise reads ONE scratch copy per process (TT3s5bLib.Path), never the real DB. The fixture (LibBase / LibOld / LibNew / WForm / P.dpr / w.rules) is written line for line as the runner writes it (line numbers 20 / 22 / 25 / 26 / 28 are asserted). stdout only is parsed, as the runner discards stderr. Spawns the private engine; no real DB. Category t4fs12.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_pas_uses_with_members.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs12')]
  TDLT4fs12PasUsesWithMembersTest = class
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
    procedure T1PasUsesCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  DLT.Paths,
  DLT.Process,
  DLT.T3s5b.Common,
  DLT.T4f.Common;

const
  IdV = 'V the fixture PROJECT index was built';
  IdS0 = 'S0 dry run exits 0 and carries pas_uses[]';
  IdC1 = 'C1 POSITIVE CONTROL: the plain site pic1.DoOld(1) is on the DoOld row (line 20)';
  IdW1 = 'W1 with pic1 do DoOld(2): the with-body line 22 is on the same row -- lines 20,22, unmapped, resolved';
  IdW2 = 'W2 with pic1 do begin MidOnly: line 25, declared_in TOldMid, unmapped';
  IdW3 = 'W3 with pic1 do begin Caption := : line 26, status mapped (#link Caption <- Caption)';
  IdR1 = 'R1 project --db only: pic1.Tag (TComponent, RTL) is member-not-found with an EMPTY kind, line 28';
  IdL1 = 'L1 + the platform library --db: pic1.Tag is same-name, property, declaring_unit System.Classes';

  LibBase = 'unit LibBase;'#10#10'interface'#10#10'uses'#10'  Classes;'#10#10'type'#10'  TPicBase = class(TComponent)'#10'  private'#10 +
    '    FTag2: Integer;'#10'  public'#10'    procedure Refresh(A: Integer; const B: string);'#10'  published'#10 +
    '    property Tag2: Integer read FTag2 write FTag2;'#10'  end;'#10#10'implementation'#10#10 +
    'procedure TPicBase.Refresh(A: Integer; const B: string);'#10'begin'#10'end;'#10#10'end.'#10;

  LibOld = 'unit LibOld;'#10#10'interface'#10#10'uses'#10'  Classes, LibBase;'#10#10'const'#10'  OLD_MAX = 5;'#10#10'type'#10 +
    '  TSrcPic = class(TPersistent)'#10'  private'#10'    FData: string;'#10'  published'#10'    property Data: string read FData write FData;'#10'  end;'#10#10 +
    '  TOldMid = class(TPicBase)'#10'  public'#10'    procedure MidOnly;'#10'  end;'#10#10'  TPicOld = class(TOldMid)'#10'  private'#10 +
    '    FPicture: TSrcPic;'#10'    FCaption: string;'#10'    FOnPaint: TNotifyEvent;'#10'  public'#10'    procedure DoOld(X: Integer);'#10 +
    '    function OldOnly: Integer;'#10'  published'#10'    property Picture: TSrcPic read FPicture write FPicture;'#10 +
    '    property Caption: string read FCaption write FCaption;'#10'    property OnPaint: TNotifyEvent read FOnPaint write FOnPaint;'#10'  end;'#10#10 +
    'function OldGlobal(A: Integer): Integer;'#10#10'implementation'#10#10'procedure TOldMid.MidOnly;'#10'begin'#10'end;'#10#10 +
    'procedure TPicOld.DoOld(X: Integer);'#10'begin'#10'end;'#10#10'function TPicOld.OldOnly: Integer;'#10'begin'#10'  Result:= 0;'#10'end;'#10#10 +
    'function OldGlobal(A: Integer): Integer;'#10'begin'#10'  Result:= A;'#10'end;'#10#10'end.'#10;

  LibNew = 'unit LibNew;'#10#10'interface'#10#10'uses'#10'  Classes, LibBase;'#10#10'type'#10'  TDstGlyph = class(TPersistent)'#10'  private'#10 +
    '    FData: string;'#10'  published'#10'    property Data: string read FData write FData;'#10'  end;'#10#10'  TPicNew = class(TPicBase)'#10'  private'#10 +
    '    FGlyph: TDstGlyph;'#10'    FCaption: string;'#10'  published'#10'    property Glyph: TDstGlyph read FGlyph write FGlyph;'#10 +
    '    property Caption: string read FCaption write FCaption;'#10'  end;'#10#10'implementation'#10#10'end.'#10;

  // Line numbers are asserted below -- keep the body as is.
  WForm = 'unit WForm;'#10#10'interface'#10#10'uses'#10'  Classes, LibBase, LibOld;'#10#10'type'#10'  TWForm = class(TComponent)'#10'    pic1: TPicOld;'#10 +
    '    procedure Run;'#10'  end;'#10#10'implementation'#10#10'{$R *.dfm}'#10#10'procedure TWForm.Run;'#10'begin'#10'  pic1.DoOld(1);'#10 +
    '  with pic1 do'#10'    DoOld(2);'#10'  with pic1 do'#10'  begin'#10'    MidOnly;'#10'    Caption := ''y'';'#10'  end;'#10'  pic1.Tag := 1;'#10'end;'#10#10'end.'#10;

type
  /// <summary>One convert-apply run: exit code, stdout and the parsed JSON object (nil when none).</summary>
  TApplyRun = record
    Code: Integer;
    Out: string;
    J: TJSONObject;
  end;

/// <summary>The runners' J: convert-apply of WForm.pas against the given --db list; stdout only; the JSON starts at the first brace.</summary>
function ApplyJson(pFx: TC4Fx; const pDbs: array of string): TApplyRun;
begin
  var Args: TArray<string>:= ['convert-apply', '--unit', pFx.P('WForm.pas'), '--rules', pFx.P('w.rules'), '--format', 'json'];
  for var D: string in pDbs do
    Args:= Args + ['--db', TT4fDb.Guard(D)];
  var R: TDLProcResult:= TDLProcess.Run(TDLPaths.EngineExe, Args, '');
  Result.Code:= R.ExitCode;
  Result.Out:= R.StdOut;
  Result.J:= nil;
  var Start: Integer:= R.StdOut.IndexOf('{');
  if Start >= 0 then
    Result.J:= TJSONObject.ParseJSONValue(R.StdOut.Substring(Start)) as TJSONObject;
end;

/// <summary>The runners' Row: the first pas_uses row of instance pic1 and the given member; nil when none.</summary>
function RowOf(const pRun: TApplyRun; const pMember: string): TJSONObject;
begin
  Result:= nil;
  if (pRun.J = nil) or (pRun.J.GetValue('pas_uses') is not TJSONArray) then
    Exit;
  for var V: TJSONValue in TJSONArray(pRun.J.GetValue('pas_uses')) do
    if (V is TJSONObject) and (V.GetValue<string>('instance', '') = 'pic1') and (V.GetValue<string>('member', '') = pMember) then
      Exit(TJSONObject(V));
end;

/// <summary>The runners' Lines: the row's lines joined with commas; '&lt;none&gt;' for no row.</summary>
function LinesOf(pRow: TJSONObject): string;
begin
  if pRow = nil then
    Exit('<none>');
  Result:= '';
  var Arr: TJSONValue:= pRow.GetValue('lines');
  if Arr is TJSONArray then
    for var V: TJSONValue in TJSONArray(Arr) do
      Result:= Result + (if Result = '' then '' else ',') + V.Value;
end;

/// <summary>The runners' Show: the row as compact JSON; '&lt;no row&gt;' for none.</summary>
function ShowRow(pRow: TJSONObject): string;
begin
  Result:= (if pRow = nil then '<no row>' else pRow.ToJSON);
end;

/// <summary>A string member of a row; '' when the row or the key is absent.</summary>
function Str(pRow: TJSONObject; const pKey: string): string;
begin
  Result:= (if pRow = nil then '' else pRow.GetValue<string>(pKey, ''));
end;

procedure TDLT4fs12PasUsesWithMembersTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs12-pasuses');
  try
    Fx.Put('LibBase.pas', LibBase);
    Fx.Put('LibOld.pas', LibOld);
    Fx.Put('LibNew.pas', LibNew);
    Fx.Put('WForm.pas', WForm);
    Fx.Put('WForm.dfm', 'object WForm: TWForm'#10'  object pic1: TPicOld'#10'    Caption = ''p'''#10'  end'#10'end'#10);
    Fx.Put('P.dpr', 'program P;'#10#10'uses'#10'  LibBase, LibOld, LibNew, WForm;'#10#10'begin'#10'end.'#10);
    Fx.Put('w.rules', '#convert TPicOld -> TPicNew'#10'#link Caption <- Caption'#10);
    var Db: string:= TT4fDb.Guard(Fx.P('fx.sqlite'));
    TDLProcess.Run(TDLPaths.EngineExe, ['index', '--project', Fx.P('P.dpr'), '--db', Db], '');
    FRec.Add(IdV, TFile.Exists(Db), Db);
    var Run: TApplyRun:= ApplyJson(Fx, [Db]);
    try
      FRec.Add(IdS0, (Run.Code = 0) and (Run.J <> nil) and (Run.J.GetValue('pas_uses') <> nil), Run.Out);
      var DoOld: TJSONObject:= RowOf(Run, 'DoOld');
      FRec.Add(IdC1, (DoOld <> nil) and (',' + LinesOf(DoOld) + ',').Contains(',20,'), ShowRow(DoOld));
      FRec.Add(IdW1, (LinesOf(DoOld) = '20,22') and (Str(DoOld, 'status') = 'unmapped') and (Str(DoOld, 'resolution') = 'resolved'), ShowRow(DoOld));
      var Mid: TJSONObject:= RowOf(Run, 'MidOnly');
      FRec.Add(IdW2, (LinesOf(Mid) = '25') and (Str(Mid, 'declared_in') = 'TOldMid') and (Str(Mid, 'status') = 'unmapped'), ShowRow(Mid));
      var Cap: TJSONObject:= RowOf(Run, 'Caption');
      FRec.Add(IdW3, (LinesOf(Cap) = '26') and (Str(Cap, 'status') = 'mapped'), ShowRow(Cap));
      var Tag: TJSONObject:= RowOf(Run, 'Tag');
      FRec.Add(IdR1, (LinesOf(Tag) = '28') and (Str(Tag, 'resolution') = 'member-not-found') and (Str(Tag, 'kind') = ''), ShowRow(Tag));
    finally
      Run.J.Free;
    end;
    if TT3s5bLib.Available then
    begin
      var RunL: TApplyRun:= ApplyJson(Fx, [Db, TT3s5bLib.Path]);
      try
        var TagL: TJSONObject:= RowOf(RunL, 'Tag');
        FRec.Add(IdL1, (Str(TagL, 'status') = 'same-name') and (Str(TagL, 'kind') = 'property') and (Str(TagL, 'declaring_unit') = 'System.Classes'), ShowRow(TagL));
      finally
        RunL.J.Free;
      end;
    end
    else
      FRec.Add(IdL1, True, 'SKIP: no platform library DB (the runner SKIPs L1 without -LibDb)');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs12PasUsesWithMembersTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs12PasUsesWithMembersTest.T1PasUsesCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1PasUsesCheck', [IdV, IdS0, IdC1, IdW1, IdW2, IdW3, IdR1, IdL1]);
  TDUnitX.RegisterTestFixture(TDLT4fs12PasUsesWithMembersTest);

end.
