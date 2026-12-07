unit DLT.T4cs6.RenameB01Cast;

/// <summary>Twin of run_v1511_RENAME_b01_cast.ps1 (B01 proof half, 1.51.1): `rename --plan` decides an unbound member whose receiver is a HARD CAST `TEdit(FControls[i]).Text` by the cast type instead of refusing [receiver-untyped]. Fixture tests\autotest\fixtures\v1511-RENAME\b01: lib\ is a miniature VCL indexed on its own as the library DB, src\ holds the target uTok.TToken.Text and the casts in uUse.pas.</summary>
/// <remarks>5 runner checks -> 5 tests, 1:1 (ids = the runner Check names). Two spawned index runs (lib, src), then one rename plan with --library-db pointing at the lib index; the plan JSON is read with TJSONObject. Category t4cs6.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v1511_RENAME_b01_cast.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs6')]
  TDLT4cs6RenameB01CastTest = class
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
    procedure T4cs6RenameB01_Check(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  System.IOUtils,
  System.JSON,
  DLT.T3s1.Common,
  DLT.T4cs6.Common;

const
  ID_B0 = 'b0 the plan is JSON';
  ID_B1 = 'b1 the 4 library-type casts are decided: no refusal on their lines';
  ID_B2 = 'b2 POSITIVE CONTROL: the routine call MakeCtl(...).Text still refuses [receiver-untyped]';
  ID_B3 = 'b3 the edits are the target''s only (declaration, TToken / TTokenEx casts)';
  ID_B4 = 'b4 one undecided occurrence in all';
  DECL_LINE = 8;

/// <summary>1-based line of the first line of a file that contains a literal needle (ordinal); 0 when none.</summary>
function LitLine(const pFile, pNeedle: string): Integer;
begin
  Result:= 0;
  var L: TArray<string>:= TFile.ReadAllLines(pFile);
  for var N: Integer:= 0 to High(L) do
    if L[N].Contains(pNeedle) then
      Exit(N + 1);
end;



procedure TDLT4cs6RenameB01CastTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs6renameb01');
  try
    Fx.CopyFixture('tests\autotest\fixtures\v1511-RENAME\b01\src', 'src');
    Fx.CopyFixture('tests\autotest\fixtures\v1511-RENAME\b01\lib', 'lib');
    var Use: string:= Fx.P('src\uUse.pas');
    TT3.Go(Fx, ['index', Fx.P('lib'), '--db', Fx.P('lib.sqlite'), '--library-db', 'none']);
    TT3.Go(Fx, ['index', Fx.P('src'), '--db', Fx.P('fx.sqlite'), '--library-db', 'none']);
    var O: string:= TT3.Go(Fx, ['rename', '--kind', 'symbol', '--name', 'uTok.TToken.Text', '--to', 'Caption', '--db', Fx.P('fx.sqlite'),
      '--library-db', Fx.P('lib.sqlite'), '--plan', '--json']).StdOut;
    var J: TJSONValue:= TT4cs6.Json(O);
    try
      FRec.Add(ID_B0, (J is TJSONObject), O);
      var Refusals: TJSONArray:= nil;
      var Edits: TJSONArray:= nil;
      if J is TJSONObject then
      begin
        Refusals:= TJSONObject(J).GetValue('refusals') as TJSONArray;
        Edits:= TJSONObject(J).GetValue('edits') as TJSONArray;
      end;
      var CastLines: TArray<Integer>:= [LitLine(Use, 'kEdit : TEdit('), LitLine(Use, 'kCombo: TComboBox('),
        LitLine(Use, 'AValue:= TEdit('), LitLine(Use, 'AValue:= TComboBox(')];
      var Refused: Integer:= 0;
      var MkLine: Integer:= LitLine(Use, 'MakeCtl(');
      var MkCount: Integer:= 0;
      var MkKind: string:= '';
      var RefCount: Integer:= 0;
      if Refusals <> nil then
      begin
        RefCount:= Refusals.Count;
        for var R: TJSONValue in Refusals do
        begin
          if TT4cs6.Has(CastLines, TT4cs6.Int(R, 'line')) then
            Inc(Refused);
          if TT4cs6.Int(R, 'line') = MkLine then
          begin
            Inc(MkCount);
            MkKind:= TT4cs6.Str(R as TJSONObject, 'kind');
          end;
        end;
      end;
      FRec.Add(ID_B1, Refused = 0, IntToStr(Refused) + ' refusals on cast lines');
      FRec.Add(ID_B2, (MkCount = 1) and (MkKind = 'receiver-untyped'), O);
      var Got: TArray<Integer>:= nil;
      if Edits <> nil then
        for var E: TJSONValue in Edits do
          Got:= Got + [TT4cs6.Int(E, 'line')];
      var Want: TArray<Integer>:= [DECL_LINE, LitLine(Use, 'kTok  : TToken('), LitLine(Use, 'kTokEx: TTokenEx('), LitLine(Use, 'AValue:= TToken(')];
      FRec.Add(ID_B3, TT4cs6.SortedShow(Got) = TT4cs6.SortedShow(Want), 'edits: ' + TT4cs6.SortedShow(Got) + ' want: ' + TT4cs6.SortedShow(Want));
      FRec.Add(ID_B4, RefCount = 1, 'refusals: ' + IntToStr(RefCount));
    finally
      J.Free;
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs6RenameB01CastTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs6RenameB01CastTest.T4cs6RenameB01_Check(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4cs6RenameB01_Check', [
    ID_B0,
    ID_B1,
    ID_B2,
    ID_B3,
    ID_B4]);
  TDUnitX.RegisterTestFixture(TDLT4cs6RenameB01CastTest);

end.
