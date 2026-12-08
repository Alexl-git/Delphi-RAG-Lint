unit DLT.T4fs2.IndexFillPropTypes;

/// <summary>Twin of run_index_fill_prop_types.ps1 (owner ruling 2026-10-29): `index` FILLS the type of a bare re-published property
/// (`published property Text;`) at index time -- (1) a full index writes ': string' for TDerived.Text and TMid.Text, the WHOLE generic type of
/// Map and the element type of an indexed property, TBase.Text keeps its own string; (2) an unresolvable ancestor (TOrphan.Caption) stays empty;
/// (3) `query --name Text --json` and a read-only hover show the stored type; (4) an incremental run after TBase.Text becomes Integer re-fills
/// both re-publications in the UNCHANGED unit (scoped to 4 rows) and a no-change run skips the pass; (5) bare rows blanked back to empty are
/// filled by a run that parses nothing; (6) `hover --write-back` is rejected.</summary>
/// <remarks>One test per Check line of the runner (23). The runner blanks the rows with python and SKIPs (5) without it; the twin does the
/// same UPDATE through FireDAC SQLite on the scratch DB (no interpreter), so (5) always runs. Every engine call is spawned. Category t4fs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_index_fill_prop_types.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs2')]
  TDLT4fs2IndexFillPropTypesTest = class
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
    procedure T1IndexFillPropTypesCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.JSON,
  Winapi.Windows,
  Data.DB,
  FireDAC.Comp.Client,
  FireDAC.Stan.Def,
  FireDAC.Stan.Async,
  FireDAC.Phys.SQLite,
  FireDAC.Stan.Param,
  FireDAC.DApt,
  DLT.Process,
  DLT.T4f.Common,
  DLT.T4fs2.Common;

const
  BASE_TEXT = '''
    unit uBase;

    interface

    uses System.Generics.Collections;

    type
      TBase = class(TObject)
      private
        FText: string;
        FMap: TDictionary<string, Integer>;
        function GetItem(I: Integer): TObject;
      protected
        property Text: string read FText write FText;
        property Map: TDictionary<string, Integer> read FMap write FMap;
        property Items[I: Integer]: TObject read GetItem; default;
      end;

    implementation

    function TBase.GetItem(I: Integer): TObject;
    begin
      Result:= nil;
    end;

    end.
    ''';
  DERIVED_TEXT = '''
    unit uDerived;

    interface

    uses uBase;

    type
      TMid = class(TBase)
      public
        property Text;
      end;

      TDerived = class(TMid)
      published
        property Text;
        property Map;
        property Items;
      end;

      TOrphan = class(TNowhere)
      published
        property Caption;
      end;

    implementation

    end.
    ''';
  OTHER_TEXT = 'unit uOther;'#13#10#13#10'interface'#13#10#13#10'implementation'#13#10#13#10'end.'#13#10;
  Q_TEXT = 'uDerived.TDerived.Text';
  Q_MID = 'uDerived.TMid.Text';
  SECOND_MS = 1100;

function Got(const pValue: string): string;
begin
  Result:= 'got: [' + pValue + ']';
end;

function StageLines(const pOut, pNeedle: string): string;
begin
  Result:= TS2.Lines(pOut, pNeedle);
end;

/// <summary>The runner's python one-liner: blank the two re-publication signatures and drop the prop_types_filled marker.</summary>
procedure BlankRows(const pDb: string);
begin
  var C: TFDConnection:= TFDConnection.Create(nil);
  try
    C.DriverName:= 'SQLite';
    C.Params.Values['Database']:= TT4fDb.Guard(pDb);
    C.LoginPrompt:= False;
    C.Open;
    C.ExecSQL('update symbols set signature = '''' where kind = ''property'' and qualified_name in (:a, :b)', [Q_TEXT, Q_MID]);
    C.ExecSQL('delete from schema_meta where key = ''prop_types_filled''');
  finally
    C.Free;
  end;
end;

procedure TDLT4fs2IndexFillPropTypesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs2fill');
  try
    Fx.Put('src\uBase.pas', BASE_TEXT);
    Fx.Put('src\uDerived.pas', DERIVED_TEXT);
    var Src: string:= Fx.P('src');
    var Db: string:= TT4fDb.Guard(Fx.P('fill.sqlite'));
    // ---- (1) a full index fills the re-publications
    var R: TDLProcResult:= TS2.Go(Fx, ['index', Src, '--db', Db]);
    FRec.Add('index exits 0', R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode));
    FRec.Add('index announces the prop-types stage', TS2.Rx(R.Both, 'stage: prop-types'), IntToStr(R.Both.Length) + ' chars');
    FRec.Add('TDerived.Text = : string', TS2.SigOf(Fx, Db, Q_TEXT) = ': string', Got(TS2.SigOf(Fx, Db, Q_TEXT)));
    FRec.Add('TMid.Text = : string', TS2.SigOf(Fx, Db, Q_MID) = ': string', Got(TS2.SigOf(Fx, Db, Q_MID)));
    FRec.Add('generic: TDerived.Map keeps the WHOLE type', TS2.SigOf(Fx, Db, 'uDerived.TDerived.Map') = ': TDictionary<string, Integer>',
      Got(TS2.SigOf(Fx, Db, 'uDerived.TDerived.Map')));
    FRec.Add('indexed: TDerived.Items = : TObject', TS2.SigOf(Fx, Db, 'uDerived.TDerived.Items') = ': TObject', Got(TS2.SigOf(Fx, Db, 'uDerived.TDerived.Items')));
    FRec.Add('CONTROL: TBase.Text keeps its own extracted string', TS2.SigOf(Fx, Db, 'uBase.TBase.Text') = 'string', Got(TS2.SigOf(Fx, Db, 'uBase.TBase.Text')));
    // ---- (2) an unresolvable ancestor is left empty
    FRec.Add('TOrphan.Caption stays empty', TS2.SigOf(Fx, Db, 'uDerived.TOrphan.Caption') = '', Got(TS2.SigOf(Fx, Db, 'uDerived.TOrphan.Caption')));
    // ---- (3) query and a read-only hover see the stored type
    var Hits: Integer:= 0;
    var Sig: string:= '';
    var QJ: TJSONValue:= TJSONObject.ParseJSONValue(TS2.Txt(Fx, ['query', '--name', 'Text', '--db', Db, '--json']));
    try
      var Stack: TArray<TJSONValue>:= [QJ];
      while Length(Stack) > 0 do
      begin
        var V: TJSONValue:= Stack[High(Stack)];
        SetLength(Stack, Length(Stack) - 1);
        if V is TJSONObject then
        begin
          if TJSONObject(V).GetValue<string>('qualified_name', '') = Q_TEXT then
          begin
            Inc(Hits);
            Sig:= TJSONObject(V).GetValue<string>('signature', '');
          end;
          for var P: TJSONPair in TJSONObject(V) do
            Stack:= Stack + [P.JsonValue];
        end
        else if V is TJSONArray then
          for var E: TJSONValue in TJSONArray(V) do
            Stack:= Stack + [E];
      end;
    finally
      QJ.Free;
    end;
    FRec.Add('query --name Text --json carries : string for TDerived.Text', (Hits = 1) and (Sig = ': string'), Format('got: [%d row(s), sig=%s]', [Hits, Sig]));
    var H: TJSONObject:= TS2.Obj(TS2.Hover(Fx, Db, Q_TEXT, 'json'));
    try
      FRec.Add('hover json type = string', (H <> nil) and SameText(H.GetValue<string>('type', ''), 'string'), 'got: [' + TS2.Cut(TS2.Hover(Fx, Db, Q_TEXT, 'json')) + ']');
      FRec.Add('hover json declared_in = uBase.TBase', (H <> nil) and SameText(H.GetValue<string>('declared_in', ''), 'uBase.TBase'));
    finally
      H.Free;
    end;
    // ---- (4) incremental: the ancestor changes type, the unchanged unit follows
    Sleep(SECOND_MS);
    Fx.Put('src\uOther.pas', OTHER_TEXT);
    TS2.Go(Fx, ['index', Src, '--db', Db]);
    Sleep(SECOND_MS);
    Fx.Put('src\uBase.pas', BASE_TEXT.Replace('FText: string', 'FText: Integer').Replace('Text: string read', 'Text: Integer read'));
    R:= TS2.Go(Fx, ['index', Src, '--db', Db]);
    FRec.Add('incremental index exits 0', R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode));
    FRec.Add('incremental re-checks only the affected rows (4 of 5)', TS2.Rx(R.Both, 'prop-types: 4 bare re-publication\(s\), 2 filled, 0 unresolved'),
      StageLines(R.Both, 'prop-types:'));
    FRec.Add('premise: TBase.Text is Integer now', TS2.SigOf(Fx, Db, 'uBase.TBase.Text') = 'Integer', Got(TS2.SigOf(Fx, Db, 'uBase.TBase.Text')));
    FRec.Add('TDerived.Text = : Integer', TS2.SigOf(Fx, Db, Q_TEXT) = ': Integer', Got(TS2.SigOf(Fx, Db, Q_TEXT)));
    FRec.Add('TMid.Text = : Integer', TS2.SigOf(Fx, Db, Q_MID) = ': Integer', Got(TS2.SigOf(Fx, Db, Q_MID)));
    R:= TS2.Go(Fx, ['index', Src, '--db', Db]);
    FRec.Add('no-change re-index keeps : Integer', TS2.SigOf(Fx, Db, Q_TEXT) = ': Integer', Got(TS2.SigOf(Fx, Db, Q_TEXT)));
    FRec.Add('no-change re-index skips the pass (marker)', TS2.Rx(R.Both, 'stage: prop-types -- skipped'), StageLines(R.Both, 'prop-types'));
    // ---- (5) an existing unfilled index is filled by the next run (nothing parsed)
    BlankRows(Db);
    FRec.Add('premise: rows blanked like a pass-less index', TS2.SigOf(Fx, Db, Q_TEXT) = '', Got(TS2.SigOf(Fx, Db, Q_TEXT)));
    R:= TS2.Go(Fx, ['index', Src, '--db', Db]);
    FRec.Add('prop-types stage ran on a run that parsed nothing', TS2.Rx(R.Both, 'prop-types: 5 bare re-publication\(s\), 2 filled, 1 unresolved'),
      StageLines(R.Both, 'prop-types'));
    FRec.Add('TDerived.Text re-filled = : Integer', TS2.SigOf(Fx, Db, Q_TEXT) = ': Integer', Got(TS2.SigOf(Fx, Db, Q_TEXT)));
    FRec.Add('TMid.Text re-filled = : Integer', TS2.SigOf(Fx, Db, Q_MID) = ': Integer', Got(TS2.SigOf(Fx, Db, Q_MID)));
    // ---- (6) hover --write-back is removed
    FRec.Add('hover --write-back is rejected (non-zero exit)', TS2.Go(Fx, ['hover', '--qname', Q_TEXT, '--db', Db, '--write-back']).ExitCode <> 0);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs2IndexFillPropTypesTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT4fs2IndexFillPropTypesTest.T1IndexFillPropTypesCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  //REGISTRY-BEGIN
  TC4Registry.Add('T1IndexFillPropTypesCheck', [
    'index exits 0', 'index announces the prop-types stage', 'TDerived.Text = : string', 'TMid.Text = : string',
    'generic: TDerived.Map keeps the WHOLE type', 'indexed: TDerived.Items = : TObject', 'CONTROL: TBase.Text keeps its own extracted string',
    'TOrphan.Caption stays empty', 'query --name Text --json carries : string for TDerived.Text', 'hover json type = string',
    'hover json declared_in = uBase.TBase', 'incremental index exits 0', 'incremental re-checks only the affected rows (4 of 5)',
    'premise: TBase.Text is Integer now', 'TDerived.Text = : Integer', 'TMid.Text = : Integer', 'no-change re-index keeps : Integer',
    'no-change re-index skips the pass (marker)', 'premise: rows blanked like a pass-less index', 'prop-types stage ran on a run that parsed nothing',
    'TDerived.Text re-filled = : Integer', 'TMid.Text re-filled = : Integer', 'hover --write-back is rejected (non-zero exit)']);
  //REGISTRY-END
  TDUnitX.RegisterTestFixture(TDLT4fs2IndexFillPropTypesTest);

end.
