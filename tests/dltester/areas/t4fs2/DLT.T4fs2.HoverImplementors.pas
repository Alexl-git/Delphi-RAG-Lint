unit DLT.T4fs2.HoverImplementors;

/// <summary>Twin of run_hover_implementors.ps1 (1.44 C22): hovering an INTERFACE METHOD names the methods that answer it ("Implemented by"),
/// in plain, md and json; a class method and a plain method must NOT carry the line (negative control); the fixture index really holds
/// the answering methods (V2).</summary>
/// <remarks>One test per Check line of the runner (17). Every engine call is spawned; the fixture lives in a TC4Fx scratch folder. Category t4fs2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_hover_implementors.ps1 twin.</summary>
  [TestFixture]
  [Category('t4fs2')]
  TDLT4fs2HoverImplementorsTest = class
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
    procedure T1HoverImplementorsCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  DLT.T4fs2.Common;

const
  FIXTURE = '''
    unit uFixM;

    interface

    type
      IWorker = interface
        ['{11111111-1111-1111-1111-111111111111}']
        function Work: Integer;
      end;

      TWorkerAlpha = class(TInterfacedObject, IWorker)
      public
        function Work: Integer;
        procedure Plain;
      end;

      TWorkerBeta = class(TInterfacedObject, IWorker)
      public
        function Work: Integer;
      end;

    implementation

    function TWorkerAlpha.Work: Integer;
    begin
      Result := 1;
    end;

    procedure TWorkerAlpha.Plain;
    begin
    end;

    function TWorkerBeta.Work: Integer;
    begin
      Result := 2;
    end;

    end.
    ''';
  FORMATS: array[0..2] of string = ('plain', 'md', 'json');
  CLASS_METHODS: array[0..1] of string = ('uFixM.TWorkerAlpha.Work', 'uFixM.TWorkerAlpha.Plain');

procedure TDLT4fs2HoverImplementorsTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4fs2himpl');
  try
    Fx.Put('src\uFixM.pas', FIXTURE);
    var Db: string:= Fx.P('fx.sqlite');
    TS2.Index(Fx, Fx.P('src'), Db);
    FRec.Add('V the fixture index was built', FileExists(Db), Db);
    var Impl: string:= TS2.Txt(Fx, ['implementors', '--target', 'IWorker.Work', '--db', Db]);
    FRec.Add('V2 POSITIVE CONTROL implementors answers TWorkerAlpha.Work for IWorker.Work', TS2.Rx(Impl, 'TWorkerAlpha'), Impl);
    for var Fmt: string in FORMATS do
    begin
      var H: string:= TS2.Hover(Fx, Db, 'uFixM.IWorker.Work', Fmt);
      FRec.Add('C22 [' + Fmt + '] interface method hover has an ''Implemented by'' line', TS2.Rx(H, 'Implemented by'), TS2.Cut(H));
      FRec.Add('C22 [' + Fmt + '] it names TWorkerAlpha.Work', TS2.Rx(H, 'TWorkerAlpha\.Work'), TS2.Cut(H));
      FRec.Add('C22 [' + Fmt + '] it names TWorkerBeta.Work', TS2.Rx(H, 'TWorkerBeta\.Work'), TS2.Cut(H));
    end;
    for var Q: string in CLASS_METHODS do
      for var Fmt: string in FORMATS do
      begin
        var H: string:= TS2.Hover(Fx, Db, Q, Fmt);
        FRec.Add('C22 [' + Fmt + '] ' + Q + ' is a class method: no ''Implemented by'' member line',
          TS2.Rx(H, 'Work|Plain') and not TS2.Rx(H, 'Implemented by'), TS2.Cut(H));
      end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4fs2HoverImplementorsTest.TearDownFixture;
begin
  FreeAndNil(FRec);
end;

procedure TDLT4fs2HoverImplementorsTest.T1HoverImplementorsCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

procedure Register4fs2HoverImplementors;
begin
  var Ids: TArray<string>:= ['V the fixture index was built',
    'V2 POSITIVE CONTROL implementors answers TWorkerAlpha.Work for IWorker.Work'];
  for var Fmt: string in FORMATS do
    Ids:= Ids + ['C22 [' + Fmt + '] interface method hover has an ''Implemented by'' line', 'C22 [' + Fmt + '] it names TWorkerAlpha.Work',
      'C22 [' + Fmt + '] it names TWorkerBeta.Work'];
  for var Q: string in CLASS_METHODS do
    for var Fmt: string in FORMATS do
      Ids:= Ids + ['C22 [' + Fmt + '] ' + Q + ' is a class method: no ''Implemented by'' member line'];
  TC4Registry.Add('T1HoverImplementorsCheck', Ids);
end;

initialization
  Register4fs2HoverImplementors;
  TDUnitX.RegisterTestFixture(TDLT4fs2HoverImplementorsTest);

end.
