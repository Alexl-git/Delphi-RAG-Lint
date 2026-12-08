unit DLT.T4cs4.ReadonlyThenWriterSameProcess;

/// <summary>Twin of run_readonly_then_writer_same_process.ps1 (batch C fix round 1): a verb that holds a read-only store and then opens a writer on the same index in the SAME process can write: `document --project P.dpr --db P.sqlite --apply --reindex` exits 0, prints no readonly-database error, writes the managed block, leaves the index fresh (a second run is a no-op) and leaves it WAL.</summary>
/// <remarks>8 runner checks -> 8 tests, 1:1. The point of the runner is in-process engine state, so the engine is a spawned child. Category t4cs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_readonly_then_writer_same_process.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs4')]
  TDLT4cs4ReadonlyThenWriterSameProcessTest = class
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
    procedure T1ReadonlyThenWriterCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Process,
  DLT.TwinKit,
  DLT.T3s1.Common;

const
  WAL_OFFSET = 18;
  WAL_VERSION = 2;
  ID_SETUP = 'setup: project index built';
  ID_EXIT = 'document --project --apply --reindex exits 0';
  ID_NORO = 'no "readonly database" error';
  ID_POS = 'POSITIVE CONTROL: the run really edited the source';
  ID_BLOCK = 'the managed block was written';
  ID_EXIT2 = 'a second run exits 0';
  ID_NOOP = 'a second run is a no-op (the reindex left the index fresh)';
  ID_WAL = 'the index is still WAL (header byte 18 = 2)';

procedure TDLT4cs4ReadonlyThenWriterSameProcessTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs4rothenw');
  try
    Fx.Put('P.dpr', '''
      program P;

      uses
        uA in 'uA.pas';

      begin
        Bar;
      end.
      ''');
    Fx.Put('uA.pas', '''
      unit uA;

      interface

      procedure Foo;
      procedure Bar;

      implementation

      procedure Foo;
      begin
      end;

      procedure Bar;
      begin
        Foo;
      end;

      end.
      ''');
    var Dpr: string:= Fx.P('P.dpr');
    var UA: string:= Fx.P('uA.pas');
    var Db: string:= Fx.P('P.sqlite');
    var Ix: TDLProcResult:= TT3.Go(Fx, ['index', '--project', Dpr, '--db', Db]);
    FRec.Add(ID_SETUP, (Ix.ExitCode = 0) and TFile.Exists(Db), 'exit ' + IntToStr(Ix.ExitCode));
    var Before: string:= TTwinKit.HashOf(UA);
    var R: TDLProcResult:= TT3.Go(Fx, ['document', '--project', Dpr, '--db', Db, '--apply', '--reindex']);
    FRec.Add(ID_EXIT, R.ExitCode = 0, 'exit=' + IntToStr(R.ExitCode) + ' :: ' + R.Both);
    FRec.Add(ID_NORO, not C4Rx(R.Both, 'readonly database'), R.Both);
    FRec.Add(ID_POS, TTwinKit.HashOf(UA) <> Before, '');
    FRec.Add(ID_BLOCK, C4Rx(TFile.ReadAllText(UA), 'drag-lint:auto BEGIN'), '');
    var H: string:= TTwinKit.HashOf(UA);
    var R2: TDLProcResult:= TT3.Go(Fx, ['document', '--project', Dpr, '--db', Db, '--apply', '--reindex']);
    FRec.Add(ID_EXIT2, R2.ExitCode = 0, R2.Both);
    FRec.Add(ID_NOOP, TTwinKit.HashOf(UA) = H, '');
    var Bytes: TBytes:= TFile.ReadAllBytes(Db);
    FRec.Add(ID_WAL, (Length(Bytes) > WAL_OFFSET) and (Bytes[WAL_OFFSET] = WAL_VERSION), '');
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs4ReadonlyThenWriterSameProcessTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs4ReadonlyThenWriterSameProcessTest.T1ReadonlyThenWriterCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1ReadonlyThenWriterCheck', [ID_SETUP, ID_EXIT, ID_NORO, ID_POS, ID_BLOCK, ID_EXIT2, ID_NOOP, ID_WAL]);
  TDUnitX.RegisterTestFixture(TDLT4cs4ReadonlyThenWriterSameProcessTest);

end.
