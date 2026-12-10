unit DLT.T4cs5.RenameImplheader;

/// <summary>Twin of run_rename_implheader.ps1 (Batch D Task 2): the standalone `rename --qname u1.TThing.DoIt --to DoItNow --apply` rewrites a method's separate implementation-section header (`procedure TThing.DoIt;`) as well as the interface declaration and the call site, and leaves no stale `DoIt` token behind (case-sensitive checks).</summary>
/// <remarks>9 runner checks -> 9 tests, 1:1. Spawned engine; the UNGATED switch is set for the run. Category t4cs5.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_rename_implheader.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs5')]
  TDLT4cs5RenameImplheaderTest = class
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
    procedure T1ImplheaderCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.T4cs5.Common;  // dl:ok uses-global-census@34d1 -- REVIEWED 2026-12-07 LINT168: the twin names only the s5_ungated const of the shared Common unit by design: Common is the one fixture-constants unit of the area and the twins must stay independent of its other helpers

const
  ID_INDEX = 'index exits 0';
  ID_DB = 'db built';
  ID_EXIT = 'rename exits 0';
  ID_INTF = 'interface declaration renamed to DoItNow';
  ID_IMPL = 'implementation header renamed to TThing.DoItNow (the bug)';
  ID_CALL = 'call site renamed to t.DoItNow';
  ID_STALE_IMPL = 'no stale TThing.DoIt impl header remains';
  ID_STALE_CALL = 'no stale t.DoIt call site remains';
  ID_STALE_INTF = 'no stale interface "procedure DoIt;" decl remains';

procedure TDLT4cs5RenameImplheaderTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Saved: string:= S5SetEnv(S5_UNGATED, '1');
  var Fx: TC4Fx:= TC4Fx.Create('t4cs5implhdr');
  try
    Fx.Put('src\u1.pas', '''
      unit u1;

      interface

      type
        TThing = class
        public
          procedure DoIt;
        end;

      procedure UseIt;

      implementation

      procedure TThing.DoIt;
      begin
      end;

      procedure UseIt;
      var
        t: TThing;
      begin
        t:= TThing.Create;
        try
          t.DoIt;
        finally
          t.Free;
        end;
      end;

      end.
      ''');
    var Db: string:= Fx.P('rename.sqlite');
    var Ix: TDLProcResult:= S5Go(Fx, Fx.Work, ['index', Fx.P('src'), '--db', Db]);
    FRec.Add(ID_INDEX, Ix.ExitCode = 0, 'exit=' + IntToStr(Ix.ExitCode));
    FRec.Add(ID_DB, TFile.Exists(Db), Db);
    var R: TDLProcResult:= S5Go(Fx, Fx.Work, ['rename', '--qname', 'u1.TThing.DoIt', '--to', 'DoItNow', '--db', Db, '--apply']);
    FRec.Add(ID_EXIT, R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode) + ' ' + R.Both);
    var After: string:= Fx.Text('src\u1.pas');
    FRec.Add(ID_INTF, S5Cx(After, 'procedure\s+DoItNow;'), '');
    FRec.Add(ID_IMPL, S5Cx(After, 'procedure\s+TThing\.DoItNow;'), '');
    FRec.Add(ID_CALL, S5Cx(After, 't\.DoItNow;'), '');
    FRec.Add(ID_STALE_IMPL, not S5Cx(After, 'TThing\.DoIt;'), '');
    FRec.Add(ID_STALE_CALL, not S5Cx(After, 't\.DoIt;'), '');
    FRec.Add(ID_STALE_INTF, not S5Cx(After, 'procedure\s+DoIt;'), '');
  finally
    Fx.Free;
    S5RestoreEnv(S5_UNGATED, Saved);
  end;
end;

procedure TDLT4cs5RenameImplheaderTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs5RenameImplheaderTest.T1ImplheaderCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ImplheaderCheck', [ID_INDEX, ID_DB, ID_EXIT, ID_INTF, ID_IMPL, ID_CALL, ID_STALE_IMPL, ID_STALE_CALL, ID_STALE_INTF]);
  TDUnitX.RegisterTestFixture(TDLT4cs5RenameImplheaderTest);

end.
