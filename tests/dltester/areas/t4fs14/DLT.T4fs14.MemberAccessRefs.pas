unit DLT.T4fs14.MemberAccessRefs;

/// <summary>Twin of run_member_access_refs.ps1 (ref-gap G): a dotted access on a plain (non-Self) typed identifier emits a refs row kind='member-access' for the member (Edit1.Prop, obj.Prop: at least 3 rows for Prop), while Self.-qualified access (client) and a bare identifier read (Y := Edit1) emit none; the FLOOD CHECK indexes a real sizable CLIENT unit (ap.pas) and asserts member-access is emitted, proportionate (less than all other kinds together), the read / write / type_use / call kinds are intact and the member-access rows carry a member name.</summary>
/// <remarks>Twin of run_member_access_refs.ps1. 14 checks, label for label. The flood arm copies C:\Projects\DB\ORM3\CLIENT\ap.pas (a SOURCE file, read only) into a scratch folder; when it is absent the 8 flood checks are SKIPPED exactly as the runner (exit 77) skips them. The runner's DlSqlite reads are `sql --json` calls on the scratch DBs. Category t4fs14.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_member_access_refs.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs14')]
  TDLT4fs14MemberAccessRefsTest = class
  strict private
    FRec: TC4Rec;
    FFloodSkipped: Boolean;
  public
    /// <summary>Runs the whole script once.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the recorder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>One test per Check of the runner.</summary>
    /// <param name="pId">Check id.</param>
    [Test]
    [TestCaseProvider('DLTC4Checks')]
    procedure T1MemberAccessRefsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  System.Generics.Collections,
  DLT.Process,
  DLT.T4fs14.Common;

const
  MinPropRows = 3;
  FloodSrc = 'C:\Projects\DB\ORM3\CLIENT\ap.pas';  // dl:ok hardcoded-absolute-path@fbfe -- REVIEWED 2026-12-09 DTEST4F: the runner's fixed real-source fixture location (read-only source file, copied into scratch; absent -> the flood arm is skipped as the runner does)
  UBody =
    'unit u;'#10#10'interface'#10#10'type'#10'  TOther = class'#10'  public'#10'    Prop: Integer;'#10'    procedure Method;'#10'  end;'#10#10 +
    '  TThing = class'#10'  public'#10'    client: TOther;'#10'    Edit1: TOther;'#10'    procedure Run(other: TOther; obj: TOther);'#10'  end;'#10#10 +
    'implementation'#10#10'procedure TOther.Method;'#10'begin'#10'end;'#10#10'procedure TThing.Run(other: TOther; obj: TOther);'#10'var'#10'  Y: TOther;'#10'begin'#10 +
    '  Edit1.Prop := 5;'#10'  Y := Edit1;'#10'  obj.Prop := Edit1.Prop;'#10'  Self.client := other;'#10'  other.Method;'#10'end;'#10#10'end.'#10;

{ The rows of a sql --json answer (nil when it does not parse); the caller frees pOwner. }
function RowsOf(const pJson: string; out pOwner: TJSONValue): TJSONArray;
begin
  Result:= nil;
  pOwner:= TJSONObject.ParseJSONValue(pJson);
  if (pOwner is TJSONObject) and (TJSONObject(pOwner).GetValue('rows') is TJSONArray) then
    Result:= TJSONArray(TJSONObject(pOwner).GetValue('rows'));
end;

{ Get-Refs of the runner: the number of refs rows with this name_text and kind. }
function RefCount(pFx: TC4Fx; const pDb, pName, pKind: string): Integer;
begin
  var Owner: TJSONValue:= nil;
  try
    var Rows: TJSONArray:= RowsOf(TT14.Sql(pFx, pDb, 'SELECT name_text, kind, start_line, start_col FROM refs WHERE name_text = ''' + pName.Replace('''', '''''') +
      ''' AND kind = ''' + pKind.Replace('''', '''''') + ''' ORDER BY start_line'), Owner);
    Result:= (if Rows <> nil then Rows.Count else 0);
  finally
    Owner.Free;
  end;
end;

procedure TDLT4fs14MemberAccessRefsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  FFloodSkipped:= False;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs14-memberaccess');
  try
    Fx.Put('fixture\u.pas', UBody);
    var Db: string:= Fx.P('memberAccess.sqlite');
    var Idx: TDLProcResult:= TT14.Idx(Fx, Fx.P('fixture'), Db, []);
    FRec.Add('index exits 0', Idx.ExitCode = 0, 'exit=' + IntToStr(Idx.ExitCode) + '; ' + Idx.Both.Replace(#13#10, ' | ').Replace(#10, ' | '));

    // POSITIVE: Edit1.Prop / obj.Prop sites gain a member-access ref for Prop
    var Prop: Integer:= RefCount(Fx, Db, 'Prop', 'member-access');
    FRec.Add('refs has >=1 member-access row for Prop', Prop >= 1, 'rows=' + IntToStr(Prop));
    FRec.Add('at least 3 member-access rows for Prop (Edit1.Prop write, obj.Prop write, Edit1.Prop read)', Prop >= MinPropRows, 'rows=' + IntToStr(Prop));
    // NEGATIVE: over-capture guards
    var Client: Integer:= RefCount(Fx, Db, 'client', 'member-access');
    FRec.Add('refs has ZERO member-access rows for client (Self.-qualified access)', Client = 0, 'rows=' + IntToStr(Client));
    var Edit1: Integer:= RefCount(Fx, Db, 'Edit1', 'member-access');
    FRec.Add('refs has ZERO member-access rows for Edit1 (bare identifier, no member)', Edit1 = 0, 'rows=' + IntToStr(Edit1));

    // FLOOD CHECK: a real sizable unit, per-kind ref counts
    FFloodSkipped:= not TFile.Exists(FloodSrc);
    if not FFloodSkipped then
    begin
      TDirectory.CreateDirectory(Fx.P('flood\fixture'));
      TFile.Copy(FloodSrc, Fx.P('flood\fixture\ap.pas'), True);
      var FloodDb: string:= Fx.P('flood\apflood.sqlite');
      var FIdx: TDLProcResult:= TT14.Idx(Fx, Fx.P('flood\fixture'), FloodDb, []);
      FRec.Add('flood-check index exits 0', FIdx.ExitCode = 0, 'exit=' + IntToStr(FIdx.ExitCode) + '; ' + FIdx.Both.Replace(#13#10, ' | ').Replace(#10, ' | '));

      var Counts: TDictionary<string, Int64>:= TDictionary<string, Int64>.Create;
      var Owner: TJSONValue:= nil;
      try
        var Total: Int64:= 0;
        var Rows: TJSONArray:= RowsOf(TT14.Sql(Fx, FloodDb, 'SELECT kind, COUNT(*) FROM refs GROUP BY kind ORDER BY COUNT(*) DESC'), Owner);
        if Rows <> nil then
          for var R: TJSONValue in Rows do
          begin
            var N: Int64:= StrToInt64Def(TJSONArray(R).Items[1].Value, 0);
            Counts.AddOrSetValue(TJSONArray(R).Items[0].Value, N);
            Total:= Total + N;
          end;
        var Kind: TFunc<string, Int64>:= function(pKind: string): Int64
          begin
            if not Counts.TryGetValue(pKind, Result) then Result:= 0;
          end;
        var Ma: Int64:= Kind('member-access');
        var Others: Int64:= Total - Ma;
        FRec.Add('flood-check: total refs > 0', Total > 0, 'total=' + IntToStr(Total));
        FRec.Add('flood-check: member-access count > 0 (new kind emitted on a real unit)', Ma > 0, 'member-access=' + IntToStr(Ma));
        FRec.Add('flood-check: member-access is LESS than the sum of all other kinds (does not dominate)', Ma < Others,
          'member-access=' + IntToStr(Ma) + '; others=' + IntToStr(Others));
        FRec.Add('flood-check: read count > 0 (existing kind intact)', Kind('read') > 0, 'read=' + IntToStr(Kind('read')));
        FRec.Add('flood-check: write count > 0 (existing kind intact)', Kind('write') > 0, 'write=' + IntToStr(Kind('write')));
        FRec.Add('flood-check: type_use count > 0 (existing kind intact)', Kind('type_use') > 0, 'type_use=' + IntToStr(Kind('type_use')));
        FRec.Add('flood-check: call count > 0 (existing kind intact)', Kind('call') > 0, 'call=' + IntToStr(Kind('call')));
      finally
        Owner.Free;
        Counts.Free;
      end;

      // spot-check: the member-access sample rows carry a member name
      var Empty: Integer:= 0;
      var SOwner: TJSONValue:= nil;
      try
        var Sample: TJSONArray:= RowsOf(TT14.Sql(Fx, FloodDb, 'SELECT name_text, start_line, start_col FROM refs WHERE kind=''member-access'' ORDER BY start_line LIMIT 10'), SOwner);
        if Sample <> nil then
          for var S: TJSONValue in Sample do
            if (TJSONArray(S).Items[0] is TJSONNull) or (TJSONArray(S).Items[0].Value = '') then Inc(Empty);
      finally
        SOwner.Free;
      end;
      FRec.Add('flood-check: member-access sample rows carry a non-empty member name_text', Empty = 0, 'empty=' + IntToStr(Empty));
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs14MemberAccessRefsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4fs14MemberAccessRefsTest.T1MemberAccessRefsCheck(const pId: string);
begin
  if FFloodSkipped and pId.StartsWith('flood-check') then
    Assert.Pass('SKIP: flood check not run -- real fixture not found at ' + FloodSrc);
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1MemberAccessRefsCheck', ['index exits 0', 'refs has >=1 member-access row for Prop',
    'at least 3 member-access rows for Prop (Edit1.Prop write, obj.Prop write, Edit1.Prop read)', 'refs has ZERO member-access rows for client (Self.-qualified access)',
    'refs has ZERO member-access rows for Edit1 (bare identifier, no member)', 'flood-check index exits 0', 'flood-check: total refs > 0',
    'flood-check: member-access count > 0 (new kind emitted on a real unit)', 'flood-check: member-access is LESS than the sum of all other kinds (does not dominate)',
    'flood-check: read count > 0 (existing kind intact)', 'flood-check: write count > 0 (existing kind intact)', 'flood-check: type_use count > 0 (existing kind intact)',
    'flood-check: call count > 0 (existing kind intact)', 'flood-check: member-access sample rows carry a non-empty member name_text']);
  TDUnitX.RegisterTestFixture(TDLT4fs14MemberAccessRefsTest);

end.
