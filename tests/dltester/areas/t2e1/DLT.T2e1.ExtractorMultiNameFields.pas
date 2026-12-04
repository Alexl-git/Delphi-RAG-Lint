unit DLT.T2e1.ExtractorMultiNameFields;

/// <summary>The extractor emits EVERY name of a comma list of fields, class vars, globals, locals and parameters, not just the first (each first name is the positive control).</summary>
/// <remarks>Twin of testsautotest${s.runner}.ps1 (16 Checks -> 16 tests).  A stateful scenario runs once in SetupFixture; each test asserts one named outcome. Category t2e1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2e1.Common;

type
  /// <summary>run_extractor_multi_name_fields.ps1 twin.</summary>
  [TestFixture]
  [Category('t2e1')]
  TDLT2eExtractorMultiNameFieldsTest = class
  strict private
    FWork: string;
    FO: TT2eOutcomes;
  public
    /// <summary>Runs the scenario once and records every outcome.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the table and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Control: index exits 0.</summary>
    [Test] procedure IndexExitsZero;
    /// <summary>Control: first name of its list: A.</summary>
    [Test] procedure FirstA;
    /// <summary>Control: first name of its list: Message.</summary>
    [Test] procedure FirstMessage;
    /// <summary>Control: first name of its list: FX.</summary>
    [Test] procedure FirstFX;
    /// <summary>Control: first name of its list: CA.</summary>
    [Test] procedure FirstCA;
    /// <summary>Control: first name of its list: GOne.</summary>
    [Test] procedure FirstGOne;
    /// <summary>Control: first name of its list: LOne.</summary>
    [Test] procedure FirstLOne;
    /// <summary>Control: first name of its list: P1.</summary>
    [Test] procedure FirstP1;
    /// <summary>Later name emitted too: B.</summary>
    [Test] procedure LaterB;
    /// <summary>Later name emitted too: Platform.</summary>
    [Test] procedure LaterPlatform;
    /// <summary>Later name emitted too: FY.</summary>
    [Test] procedure LaterFY;
    /// <summary>Later name emitted too: FZ.</summary>
    [Test] procedure LaterFZ;
    /// <summary>Later name emitted too: CB.</summary>
    [Test] procedure LaterCB;
    /// <summary>Later name emitted too: GTwo.</summary>
    [Test] procedure LaterGTwo;
    /// <summary>Later name emitted too: LTwo.</summary>
    [Test] procedure LaterLTwo;
    /// <summary>Later name emitted too: P2.</summary>
    [Test] procedure LaterP2;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  System.Classes,
  System.Generics.Collections,
  System.RegularExpressions,
  DLT.Engine,
  DLT.Json,
  DLT.Paths,
  DLT.WorkDir;

procedure TDLT2eExtractorMultiNameFieldsTest.SetupFixture;
begin
  FO:= TT2eOutcomes.Create;
  FWork:= TDLWorkDir.New('multiname');
  TT2e.Put(TPath.Combine(FWork, 'MultiName.pas'), '''
    unit MultiName;
    interface
    type
      TRec = record
        A, B: Integer;
        Message, Platform: string;
      end;
      TCls = class
      private
        FX, FY, FZ: Integer;
        class var CA, CB: Integer;
      public
        procedure Run(P1, P2: Integer);
      end;
    var
      GOne, GTwo: Integer;
    implementation
    procedure TCls.Run(P1, P2: Integer);
    var
      LOne, LTwo: Integer;
    begin
      LOne:= P1;
      LTwo:= P2;
      FX:= LOne + LTwo;
    end;
    end.
    ''');
  var Db: string:= TPath.Combine(FWork, 'mn.sqlite');
  var Ix: TDLRunResult:= TT2e.Idx(FWork, Db);
  FO.Rec('IndexExitsZero', Ix.ExitCode = 0, 'exit=' + IntToStr(Ix.ExitCode));
  var Q: TDLSqlResult:= TT2e.Sql(Db, 'SELECT name FROM symbols');
  var Names: TList<string>:= TList<string>.Create;
  try
    for var Row: TArray<string> in Q.Rows do
      Names.Add(Row[0]);
    for var N: string in ['A', 'Message', 'FX', 'CA', 'GOne', 'LOne', 'P1'] do
      FO.Rec('First' + N, Names.Contains(N), N + ' not in symbols');
    for var N: string in ['B', 'Platform', 'FY', 'FZ', 'CB', 'GTwo', 'LTwo', 'P2'] do
      FO.Rec('Later' + N, Names.Contains(N), N + ' not emitted');
  finally
    Names.Free;
  end;
end;

procedure TDLT2eExtractorMultiNameFieldsTest.TearDownFixture;
begin
  FO.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2eExtractorMultiNameFieldsTest.IndexExitsZero;
begin
  FO.Expect('IndexExitsZero');
end;

procedure TDLT2eExtractorMultiNameFieldsTest.FirstA;
begin
  FO.Expect('FirstA');
end;

procedure TDLT2eExtractorMultiNameFieldsTest.FirstMessage;
begin
  FO.Expect('FirstMessage');
end;

procedure TDLT2eExtractorMultiNameFieldsTest.FirstFX;
begin
  FO.Expect('FirstFX');
end;

procedure TDLT2eExtractorMultiNameFieldsTest.FirstCA;
begin
  FO.Expect('FirstCA');
end;

procedure TDLT2eExtractorMultiNameFieldsTest.FirstGOne;
begin
  FO.Expect('FirstGOne');
end;

procedure TDLT2eExtractorMultiNameFieldsTest.FirstLOne;
begin
  FO.Expect('FirstLOne');
end;

procedure TDLT2eExtractorMultiNameFieldsTest.FirstP1;
begin
  FO.Expect('FirstP1');
end;

procedure TDLT2eExtractorMultiNameFieldsTest.LaterB;
begin
  FO.Expect('LaterB');
end;

procedure TDLT2eExtractorMultiNameFieldsTest.LaterPlatform;
begin
  FO.Expect('LaterPlatform');
end;

procedure TDLT2eExtractorMultiNameFieldsTest.LaterFY;
begin
  FO.Expect('LaterFY');
end;

procedure TDLT2eExtractorMultiNameFieldsTest.LaterFZ;
begin
  FO.Expect('LaterFZ');
end;

procedure TDLT2eExtractorMultiNameFieldsTest.LaterCB;
begin
  FO.Expect('LaterCB');
end;

procedure TDLT2eExtractorMultiNameFieldsTest.LaterGTwo;
begin
  FO.Expect('LaterGTwo');
end;

procedure TDLT2eExtractorMultiNameFieldsTest.LaterLTwo;
begin
  FO.Expect('LaterLTwo');
end;

procedure TDLT2eExtractorMultiNameFieldsTest.LaterP2;
begin
  FO.Expect('LaterP2');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2eExtractorMultiNameFieldsTest);

end.
