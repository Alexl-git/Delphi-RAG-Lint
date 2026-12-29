unit DLT.T4cs4.OverwriteBeforeReadTryHandler;

/// <summary>Twin of run_overwrite_before_read_try_handler.ps1 (C1): a store whose only reader is the except handler is NOT a dead store (overwrite-before-read), and the CFG fix did not make `double-free` fire twice on an inlined finally.</summary>
/// <remarks>7 runner checks -> 7 tests, 1:1 (ids = the runner's Check names). The lint-all report is a fresh-process result, so the engine is spawned; the fixture is tests\lint\try-handler-reads-body-local.pas plus the runner's inline dfshape.pas. Category t4cs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_overwrite_before_read_try_handler.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs4')]
  TDLT4cs4OverwriteBeforeReadTryHandlerTest = class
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
    procedure T1TryHandlerCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.TwinKit,
  DLT.T3s1.Common;

const
  ID_PARSED = 'control: both fixtures parsed with no errors';
  ID_RAN = 'control: the rule ran and still reports something';
  ID_LOPENED = 'a store read ONLY by the except handler is NOT reported (lopened)';
  ID_LWRITTEN = 'the same, for a second local in the same block (lwritten)';
  ID_NOBRANCH = 'CONTROL: the no-branch shape stays silent (it was never broken)';
  ID_POS = 'POSITIVE CONTROL: a genuine dead store in a try body IS still reported';
  ID_DFREE = 'REGRESSION CONTROL: no phantom double-free from the inlined finally';

procedure TDLT4cs4OverwriteBeforeReadTryHandlerTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs4obr');
  try
    TTwinKit.CopyOne(Fx, 'tests\lint\try-handler-reads-body-local.pas', 'w');
    Fx.Put('w\dfshape.pas', '''
      unit dfshape;

      interface

      type
        TP = class
        public
          function Run(const AFlag: Boolean; out AMess: string): Boolean;
        end;

      implementation

      uses
        System.Classes, System.SysUtils;

      procedure Work;
      begin
      end;

      function TP.Run(const AFlag: Boolean; out AMess: string): Boolean;
      var
        A: TStringList;
        B: TStringList;
      begin
        Result := False;
        A := TStringList.Create;
        B := TStringList.Create;
        try
          try
            Work;
            if AFlag then Exit;
            Work;
          except
            on E: Exception do
            begin
              Result := False;
              AMess  := E.Message;
            end;
          end;
        finally
          A.Free;
          B.Free;
        end;
      end;

      end.
      ''');
    var Dir: string:= Fx.P('w');
    var Db: string:= Fx.P('p.sqlite');
    var Rep: string:= Fx.P('rep.txt');
    var Idx: string:= TT3.Go(Fx, ['index', Dir, '--db', Db]).Both;
    TT3.Go(Fx, ['lint-all', '--db', Db, '--output', Rep, '--quiet']);
    var Lines: TArray<string>:= (if TFile.Exists(Rep) then TFile.ReadAllLines(Rep) else nil);
    FRec.Add(ID_PARSED, not C4Rx(Idx, '-> 0 symbols') and not C4Rx(Idx, ', [1-9]\d* errors'), Idx);
    var Obr: string:= '';
    var Dfree: Integer:= 0;
    var NoBranchHits: Integer:= 0;
    var ObrLines: Integer:= 0;
    for var L: string in Lines do
    begin
      if L.Contains('overwrite-before-read') then
      begin
        Inc(ObrLines);
        Obr:= Obr + L.ToLower + #10; { the message spells a name as the source does }
        if L.Contains('TransferNoBranch') then
          Inc(NoBranchHits);
      end;
      if L.Contains('double-free') then
        Inc(Dfree);
    end;
    FRec.Add(ID_RAN, ObrLines > 0, 'overwrite-before-read lines=' + IntToStr(ObrLines));
    FRec.Add(ID_LOPENED, not Obr.Contains('"lopened"'), 'read at `if LOpened and (not RollBackOutput)`');
    FRec.Add(ID_LWRITTEN, not Obr.Contains('"lwritten"'), 'read at `if LWritten then`');
    FRec.Add(ID_NOBRANCH, NoBranchHits = 0, 'assignment sits in the try ENTRY block, which always had its handler edge');
    FRec.Add(ID_POS, Obr.Contains('"lunread"'), 'without this, a fix that stopped analysing try bodies would pass');
    FRec.Add(ID_DFREE, Dfree = 0, 'double-free lines=' + IntToStr(Dfree));
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs4OverwriteBeforeReadTryHandlerTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs4OverwriteBeforeReadTryHandlerTest.T1TryHandlerCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1TryHandlerCheck', [ID_PARSED, ID_RAN, ID_LOPENED, ID_LWRITTEN, ID_NOBRANCH, ID_POS, ID_DFREE]);
  TDUnitX.RegisterTestFixture(TDLT4cs4OverwriteBeforeReadTryHandlerTest);

end.
