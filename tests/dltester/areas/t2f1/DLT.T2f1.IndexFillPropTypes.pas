unit DLT.T2f1.IndexFillPropTypes;

/// <summary>`index` FILLS the type of a bare re-published property (`published property Text;`) at index time: a full index fills
/// TDerived.Text / TMid.Text (': string'), keeps a generic type whole and an indexed property's element type, leaves an orphan
/// re-publication empty, query / hover show the stored type, an incremental run follows an ancestor type change (': Integer')
/// and a no-change run skips the pass, and `hover --write-back` is rejected.</summary>
/// <remarks>Twin of tests\autotest\run_index_fill_prop_types.ps1 (blocks 1, 2, 3, 4, 6 = 22 tests). NOT twinned: block 5 (rows blanked
/// in the DB through python, then a nothing-parsed run refills them): the engine's `sql` verb is read-only and a test has no
/// writer for a project DB; the runner itself skips that block without python. The runs happen once, in the fixture set-up;
/// category t2f1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_index_fill_prop_types.ps1 twin.</summary>
  [TestFixture]
  [Category('t2f1')]
  TDLT2f1IndexFillPropTypesTest = class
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
    procedure F1FillPropCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.JSON,
  DLT.Engine,
  DLT.T2f1.Common;

const
  BASE_TEXT =
    'unit uBase;'#10'interface'#10'uses System.Generics.Collections;'#10'type'#10'  TBase = class(TObject)'#10'  private'#10 +
    '    FText: string;'#10'    FMap: TDictionary<string, Integer>;'#10'    function GetItem(I: Integer): TObject;'#10'  protected'#10 +
    '    property Text: string read FText write FText;'#10'    property Map: TDictionary<string, Integer> read FMap write FMap;'#10 +
    '    property Items[I: Integer]: TObject read GetItem; default;'#10'  end;'#10'implementation'#10 +
    'function TBase.GetItem(I: Integer): TObject;'#10'begin'#10'  Result:= nil;'#10'end;'#10'end.'#10;
  DERIVED_TEXT =
    'unit uDerived;'#10'interface'#10'uses uBase;'#10'type'#10'  TMid = class(TBase)'#10'  public'#10'    property Text;'#10'  end;'#10 +
    '  TDerived = class(TMid)'#10'  published'#10'    property Text;'#10'    property Map;'#10'    property Items;'#10'  end;'#10 +
    '  TOrphan = class(TNowhere)'#10'  published'#10'    property Caption;'#10'  end;'#10'implementation'#10'end.'#10;

function SigOf(pFx: TC4Fx; const pDb, pQn: string): string;
begin
  var C: TArray<string>:= TT2f.Col0(pFx, pDb, Format('select signature from symbols where qualified_name = ''%s''', [pQn]));
  Result:= (if Length(C) = 0 then '<no row>' else C[0]);
end;

function ParseFrom(const pText: string; pOpen: Char): TJSONValue;
begin
  Result:= nil;
  var B: Integer:= pText.IndexOf(pOpen);
  if B >= 0 then
    Result:= TJSONObject.ParseJSONValue(pText.Substring(B));
end;

procedure TDLT2f1IndexFillPropTypesTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t2f1fillprop');
  try
    var Src: string:= Fx.P('src');
    var Db: string:= Fx.P('fill.sqlite');
    Fx.Put('src\uBase.pas', BASE_TEXT);
    Fx.Put('src\uDerived.pas', DERIVED_TEXT);
    // (1) a full index fills the re-publications
    var R: TDLRunResult:= TT2f.Eng(Fx, ['index', Src, '--db', Db]);
    FRec.Add('1a', R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode));
    FRec.Add('1b', C4Rx(R.Both, 'stage: prop-types'), Format('got: [%d chars]', [Length(R.Both)]));
    FRec.Add('1c', SigOf(Fx, Db, 'uDerived.TDerived.Text') = ': string', 'got: [' + SigOf(Fx, Db, 'uDerived.TDerived.Text') + ']');
    FRec.Add('1d', SigOf(Fx, Db, 'uDerived.TMid.Text') = ': string', 'got: [' + SigOf(Fx, Db, 'uDerived.TMid.Text') + ']');
    FRec.Add('1e', SigOf(Fx, Db, 'uDerived.TDerived.Map') = ': TDictionary<string, Integer>', 'got: [' + SigOf(Fx, Db, 'uDerived.TDerived.Map') + ']');
    FRec.Add('1f', SigOf(Fx, Db, 'uDerived.TDerived.Items') = ': TObject', 'got: [' + SigOf(Fx, Db, 'uDerived.TDerived.Items') + ']');
    FRec.Add('1g', SigOf(Fx, Db, 'uBase.TBase.Text') = 'string', 'got: [' + SigOf(Fx, Db, 'uBase.TBase.Text') + ']');
    // (2) an unresolvable ancestor is left empty
    FRec.Add('2', SigOf(Fx, Db, 'uDerived.TOrphan.Caption') = '', 'got: [' + SigOf(Fx, Db, 'uDerived.TOrphan.Caption') + ']');
    // (3) query and a read-only hover see the stored type
    var Sig3: string:= '';
    var Rows3: Integer:= 0;
    var Q: TJSONValue:= ParseFrom(TT2f.Eng(Fx, ['query', '--name', 'Text', '--db', Db, '--json']).StdOut, '[');
    try
      if Q is TJSONArray then
        for var Item: TJSONValue in TJSONArray(Q) do
          if C4Str(Item, 'qualified_name') = 'uDerived.TDerived.Text' then
          begin
            Inc(Rows3);
            Sig3:= C4Str(Item, 'signature');
          end;
    finally
      Q.Free;
    end;
    FRec.Add('3a', (Rows3 = 1) and (Sig3 = ': string'), Format('got: [%d row(s), sig=%s]', [Rows3, Sig3]));
    var H: TJSONValue:= ParseFrom(TT2f.Eng(Fx, ['hover', '--qname', 'uDerived.TDerived.Text', '--db', Db, '--format', 'json']).StdOut, '{');
    try
      FRec.Add('3b', C4Str(H, 'type') = 'string', 'got: [' + C4Str(H, 'type') + ']');
      FRec.Add('3c', C4Str(H, 'declared_in') = 'uBase.TBase', 'got: [' + C4Str(H, 'declared_in') + ']');
    finally
      H.Free;
    end;
    // (4) incremental: the ancestor changes type, the unchanged unit follows
    TT2f.Settle;
    Fx.Put('src\uOther.pas', 'unit uOther;'#10#10'interface'#10#10'implementation'#10#10'end.'#10);
    TT2f.Eng(Fx, ['index', Src, '--db', Db]);
    TT2f.Settle;
    Fx.Put('src\uBase.pas', BASE_TEXT.Replace('FText: string', 'FText: Integer').Replace('Text: string read', 'Text: Integer read'));
    R:= TT2f.Eng(Fx, ['index', Src, '--db', Db]);
    FRec.Add('4a', R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode));
    FRec.Add('4b', C4Rx(R.Both, 'prop-types: 4 bare re-publication\(s\), 2 filled, 0 unresolved'), 'got: [' + TT2f.Lines(R.Both, 'prop-types:') + ']');
    FRec.Add('4c', SigOf(Fx, Db, 'uBase.TBase.Text') = 'Integer', 'got: [' + SigOf(Fx, Db, 'uBase.TBase.Text') + ']');
    FRec.Add('4d', SigOf(Fx, Db, 'uDerived.TDerived.Text') = ': Integer', 'got: [' + SigOf(Fx, Db, 'uDerived.TDerived.Text') + ']');
    FRec.Add('4e', SigOf(Fx, Db, 'uDerived.TMid.Text') = ': Integer', 'got: [' + SigOf(Fx, Db, 'uDerived.TMid.Text') + ']');
    R:= TT2f.Eng(Fx, ['index', Src, '--db', Db]);
    FRec.Add('4f', SigOf(Fx, Db, 'uDerived.TDerived.Text') = ': Integer', 'got: [' + SigOf(Fx, Db, 'uDerived.TDerived.Text') + ']');
    FRec.Add('4g', C4Rx(R.Both, 'stage: prop-types -- skipped'), 'got: [' + TT2f.Lines(R.Both, 'prop-types') + ']');
    // (6) hover --write-back is removed
    R:= TT2f.Eng(Fx, ['hover', '--qname', 'uDerived.TDerived.Text', '--db', Db, '--write-back']);
    FRec.Add('6', R.ExitCode <> 0, 'exit=' + IntToStr(R.ExitCode));
  finally
    Fx.Free;
  end;
end;

procedure TDLT2f1IndexFillPropTypesTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT2f1IndexFillPropTypesTest.F1FillPropCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('F1FillPropCheck', ['1a', '1b', '1c', '1d', '1e', '1f', '1g', '2', '3a', '3b', '3c', '4a', '4b', '4c', '4d', '4e', '4f', '4g', '6']);
  TDUnitX.RegisterTestFixture(TDLT2f1IndexFillPropTypesTest);

end.
