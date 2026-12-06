unit DLT.T4as1.HandlerVarSymbol;

/// <summary>Twin of run_handler_var_symbol.ps1: an `on E: T do` exception-handler variable is indexed as a local_var symbol whose parent is the routine, Signature = the type text as written, range = the handler clause; `on T do` adds none; ordinary locals are unaffected.</summary>
/// <remarks>Same 9 checks as the runner. The runner's second half (receiver_type_text of E.Message, needs -RequireReceiverType) prints SKIP and is not a Check, so it is not a test here either. The engine is SPAWNED; sql --json rows are positional and mapped onto the column names (TTwinRows). Category t4as1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_handler_var_symbol.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as1')]
  TDLT4as1HandlerVarSymbolTest = class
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
    procedure T1HandlerVarCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.TwinKit,
  DLT.T4as1.Common;

procedure TDLT4as1HandlerVarSymbolTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4as1handlervar');
  try
    Fx.CopyFixture('tests\autotest\fixtures\handlervar', 'fixture');
    var Db: string:= Fx.P('hv.sqlite');
    var Ix: Integer:= TT4.Go(Fx, ['index', Fx.P('fixture'), '--db', Db, '--library-db', 'none']).ExitCode;
    FRec.Add('index exits 0', Ix = 0, 'exit=' + IntToStr(Ix));
    var Rows: TTwinRows:= TT4.Sql(Fx, Db, 'select qualified_name qn, signature sig, start_line sl, end_line el from symbols where kind=''local_var'' and name=''E'' order by start_line');
    FRec.Add('four local_var rows named E (3 handlers + 1 routine var)', Rows.Count = 4, 'got ' + IntToStr(Rows.Count));  // dl:ok magic-literal@0c7f -- REVIEWED 2026-12-06 DTEST4A: expected fixture line number or literal copied from the runner check
    if Rows.Count = 4 then  // dl:ok magic-literal@9fc8 -- REVIEWED 2026-12-06 DTEST4A: expected fixture line number or literal copied from the runner check
    begin
      FRec.Add('RunTwo handler 1: EConvertError, lines 21-24 clause', (Rows.Cell(0, 'qn') = 'uHandlerVar.RunTwo.E') and (Rows.Cell(0, 'sig') = 'EConvertError') and (Rows.Cell(0, 'sl') = '21') and (Rows.Cell(0, 'el') = '22'),
        Rows.Cell(0, 'qn') + ' ' + Rows.Cell(0, 'sig') + ' ' + Rows.Cell(0, 'sl') + '-' + Rows.Cell(0, 'el'));
      FRec.Add('RunTwo handler 2: Exception', (Rows.Cell(1, 'qn') = 'uHandlerVar.RunTwo.E') and (Rows.Cell(1, 'sig') = 'Exception') and (Rows.Cell(1, 'sl') = '23') and (Rows.Cell(1, 'el') = '24'),
        Rows.Cell(1, 'qn') + ' ' + Rows.Cell(1, 'sig') + ' ' + Rows.Cell(1, 'sl') + '-' + Rows.Cell(1, 'el'));
      FRec.Add('RunShadow routine var E: Integer (control)', (Rows.Cell(2, 'qn') = 'uHandlerVar.RunShadow.E') and (Rows.Cell(2, 'sig') = 'Integer') and (Rows.Cell(2, 'sl') = '42'),
        Rows.Cell(2, 'qn') + ' ' + Rows.Cell(2, 'sig') + ' ' + Rows.Cell(2, 'sl'));
      FRec.Add('RunShadow handler E: unit-qualified type kept', (Rows.Cell(3, 'qn') = 'uHandlerVar.RunShadow.E') and (Rows.Cell(3, 'sig') = 'System.SysUtils.Exception') and (Rows.Cell(3, 'sl') = '49') and (Rows.Cell(3, 'el') = '50'),
        Rows.Cell(3, 'qn') + ' ' + Rows.Cell(3, 'sig') + ' ' + Rows.Cell(3, 'sl') + '-' + Rows.Cell(3, 'el'));
      FRec.Add('handler clause ranges do not overlap', StrToIntDef(Rows.Cell(0, 'el'), 0) < StrToIntDef(Rows.Cell(1, 'sl'), 0));
    end;
    var Bare: TTwinRows:= TT4.Sql(Fx, Db, 'select s.id from symbols s join symbols p on p.id=s.parent_id where s.kind=''local_var'' and s.name=''E'' and p.name=''RunBare''');
    FRec.Add('`on Exception do` (RunBare) adds no local_var', Bare.Count = 0, 'got ' + IntToStr(Bare.Count));
    var Ctl: TTwinRows:= TT4.Sql(Fx, Db, 'select id from symbols where kind=''local_var'' and name=''S''');
    FRec.Add('control: ordinary locals S still emitted (3)', Ctl.Count = 3, 'got ' + IntToStr(Ctl.Count));  // dl:ok magic-literal@d866 -- REVIEWED 2026-12-06 DTEST4A: expected fixture line number or literal copied from the runner check
  finally
    Fx.Free;
  end;
end;

procedure TDLT4as1HandlerVarSymbolTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as1HandlerVarSymbolTest.T1HandlerVarCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1HandlerVarCheck', ['index exits 0', 'four local_var rows named E (3 handlers + 1 routine var)', 'RunTwo handler 1: EConvertError, lines 21-24 clause',
    'RunTwo handler 2: Exception', 'RunShadow routine var E: Integer (control)', 'RunShadow handler E: unit-qualified type kept', 'handler clause ranges do not overlap',
    '`on Exception do` (RunBare) adds no local_var', 'control: ordinary locals S still emitted (3)']);
  TDUnitX.RegisterTestFixture(TDLT4as1HandlerVarSymbolTest);

end.
