unit DLT.T4as4.V151ExtFacts;

/// <summary>Twin of run_v151_EXT_facts.ps1: the index records di-unresolved refs only on container calls, an interface GUID literal as the signature, `noreturn` and `sealed` directives; is-never-true fires on the sealed shapes (forward row included) and stays silent when off.</summary>
/// <remarks>Same 6 checks as the runner: the fixture folder v151-EXT is copied, one spawned `index`, four spawned `sql --json` reads, two `lint-all --json`. Category t4as4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_v151_EXT_facts.ps1 twin.</summary>
  [TestFixture]
  [Category('t4as4')]
  TDLT4as4V151ExtFactsTest = class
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
    procedure T4ExtFactsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.Generics.Collections,
  DLT.TwinKit,
  DLT.T4as1.Common;

function Column(const pRows: TTwinRows; pCol: Integer): string;
begin
  Result:= '';
  for var R: TArray<string> in pRows.Rows do
    Result:= Result + (if Result = '' then '' else ',') + R[pCol];
end;

procedure TDLT4as4V151ExtFactsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4as4extfacts');
  try
    Fx.CopyFixture('tests\autotest\fixtures\v151-EXT', 'fx');
    TT4.Go(Fx, ['index', Fx.P('fx'), '--db', Fx.Db]);
    var Di: TTwinRows:= TT4.Sql(Fx, Fx.Db, 'SELECT start_line FROM refs WHERE kind = ''di-unresolved'' ORDER BY start_line');
    var DiLines: string:= Column(Di, 0);
    FRec.Add('di-unresolved only on container calls (34,35,37)', DiLines = '34,35,37', 'got [' + DiLines + ']');
    var Guid: TTwinRows:= TT4.Sql(Fx, Fx.Db, 'SELECT signature FROM symbols WHERE kind = ''interface'' AND name = ''IShFace''');
    FRec.Add('interface GUID literal is the signature', (Guid.Count = 1) and (Guid.Rows[0][0] = '''{6D0C5B1E-1A2B-4C3D-8E9F-0A1B2C3D4E5F}'''), 'got ' + Column(Guid, 0));
    var Nr: TTwinRows:= TT4.Sql(Fx, Fx.Db, 'SELECT directives FROM symbols WHERE name = ''Halt2'' AND kind = ''procedure''');
    var HasNoReturn: Boolean:= False;
    for var R: TArray<string> in Nr.Rows do
      if (' ' + R[0] + ' ').Contains(' noreturn ') then
        HasNoReturn:= True;
    FRec.Add('noreturn recorded in directives', (Nr.Count >= 1) and HasNoReturn, 'got ' + Column(Nr, 0));
    var Sealed: TTwinRows:= TT4.Sql(Fx, Fx.Db, 'SELECT name FROM symbols WHERE kind = ''class'' AND directives = ''sealed'' ORDER BY name');
    var SealedNames: string:= Column(Sealed, 0);
    FRec.Add('sealed recorded: plain, generic, nested, full row of the forward', SealedNames = 'TShFwd,TShGen,TShInner,TShPlain', 'got [' + SealedNames + ']');
    var Lines: TList<Integer>:= TList<Integer>.Create;
    try
      for var F: TTwinFind in TT4.Finds(Fx, ['lint-all', '--db', Fx.Db, '--rule', 'is-never-true']) do
        if SameText(F.FileName, 'uSealShapes.pas') then
          Lines.Add(F.Line);
      Lines.Sort;
      var Txt: string:= '';
      for var L: Integer in Lines do
        Txt:= Txt + (if Txt = '' then '' else ',') + IntToStr(L);
      FRec.Add('is-never-true fires on the sealed shapes (41-45; 45 = forward row, closed by INC)', Txt = '41,42,43,44,45', 'got [' + Txt + ']');
    finally
      Lines.Free;
    end;
    var OffN: Integer:= 0;
    for var F: TTwinFind in TT4.Finds(Fx, ['lint-all', '--db', Fx.Db]) do
      if F.Rule = 'is-never-true' then
        Inc(OffN);
    FRec.Add('positive control: is-never-true off by default answers nothing', OffN = 0, IntToStr(OffN) + ' finding(s)');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4as4V151ExtFactsTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4as4V151ExtFactsTest.T4ExtFactsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T4ExtFactsCheck', ['di-unresolved only on container calls (34,35,37)', 'interface GUID literal is the signature', 'noreturn recorded in directives',
    'sealed recorded: plain, generic, nested, full row of the forward', 'is-never-true fires on the sealed shapes (41-45; 45 = forward row, closed by INC)',
    'positive control: is-never-true off by default answers nothing']);
  TDUnitX.RegisterTestFixture(TDLT4as4V151ExtFactsTest);

end.
