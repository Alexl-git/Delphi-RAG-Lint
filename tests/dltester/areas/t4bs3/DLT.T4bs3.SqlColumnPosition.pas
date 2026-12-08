unit DLT.T4bs3.SqlColumnPosition;

/// <summary>Twin of run_sql_column_position.ps1: sql_column symbols carry the line and column of the column name itself (not one line above): the first column on the CREATE line is the control a fix that merely added 1 to every line would break; a quoted "TABLE" column is placed at its opening quote.</summary>
/// <remarks>Same 12 checks as the runner (one test per Check line). The migration script MSFIX.SQL is written into the scratch folder; the expected line / column come from searching its lines, as the runner does. The expected numbers in the check names (lines 2-6, columns 24 3 5 3 3) are the ones that search yields. The engine is SPAWNED (DLT.T3s1.Common). Category t4bs3.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_sql_column_position.ps1 twin.</summary>
  [TestFixture]
  [Category('t4bs3')]
  TDLT4bs3SqlColumnPositionTest = class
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
    procedure T1SqlColumnPositionCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.TwinKit,
  DLT.T3s1.Common;

procedure TDLT4bs3SqlColumnPositionTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4bs3sqlcp');
  try
    var Sql: string:= '/* fixture */' + #13#10 + 'CREATE TABLE CAUSFAIL (ID INTEGER NOT NULL,' + #13#10 + '  REASON VARCHAR(40),' + #13#10 + '    NOTE_TEXT VARCHAR(200),' + #13#10 +
      '  "TABLE" VARCHAR(10),' + #13#10 + '  AMOUNT NUMERIC(10,2),' + #13#10 + '  PRIMARY KEY (ID));';
    Fx.Put('MSFIX.SQL', Sql);
    var Lines: TArray<string>:= TFile.ReadAllLines(Fx.P('MSFIX.SQL'), TEncoding.ASCII);
    var Tokens: TArray<string>:= ['ID INTEGER', 'REASON', 'NOTE_TEXT', '"TABLE"', 'AMOUNT'];
    var Names: TArray<string>:= ['ID', 'REASON', 'NOTE_TEXT', 'TABLE', 'AMOUNT'];
    FRec.Add('fixture indexed', TT3.Go(Fx, ['index', Fx.Work, '--db', Fx.Db]).ExitCode = 0);
    var Q: TTwinRows:= TT3.Sql(Fx, Fx.Db, 'SELECT name, start_line, start_col FROM symbols WHERE kind = ''sql_column'' ORDER BY start_line, start_col');
    FRec.Add('all five columns indexed (PRIMARY KEY clause is not a column)', Length(Q.Rows) = 5, 'count=' + IntToStr(Length(Q.Rows)));  // dl:ok magic-literal@32ba -- REVIEWED 2026-12-06 DTEST4B: expected fixture number or literal copied from the runner check
    for var N: Integer:= 0 to High(Names) do
    begin
      var WantLine: Integer:= -1;
      var WantCol: Integer:= -1;
      for var I: Integer:= 0 to High(Lines) do
        if Lines[I].IndexOf(Tokens[N]) >= 0 then
        begin
          WantLine:= I + 1;
          WantCol:= Lines[I].IndexOf(Tokens[N]) + 1;
          Break;
        end;
      var HaveLine: Integer:= -1;
      var HaveCol: Integer:= -1;
      for var R: TArray<string> in Q.Rows do
        if R[0] = Names[N] then
        begin
          HaveLine:= StrToIntDef(R[1], -1);
          HaveCol:= StrToIntDef(R[2], -1);
        end;
      var Label_: string:= (if N = 0 then 'ID (on the CREATE line -- the control)' else Names[N]);
      FRec.Add(Label_ + ' at line ' + IntToStr(WantLine), HaveLine = WantLine, 'got line ' + IntToStr(HaveLine));
      FRec.Add(Label_ + ' at column ' + IntToStr(WantCol), HaveCol = WantCol, 'got col ' + IntToStr(HaveCol));
    end;
  finally
    Fx.Free;
  end;
end;

procedure TDLT4bs3SqlColumnPositionTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4bs3SqlColumnPositionTest.T1SqlColumnPositionCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1SqlColumnPositionCheck', ['fixture indexed',
    'all five columns indexed (PRIMARY KEY clause is not a column)',
    'ID (on the CREATE line -- the control) at line 2',
    'ID (on the CREATE line -- the control) at column 24',
    'REASON at line 3',
    'REASON at column 3',
    'NOTE_TEXT at line 4',
    'NOTE_TEXT at column 5',
    'TABLE at line 5',
    'TABLE at column 3',
    'AMOUNT at line 6',
    'AMOUNT at column 3']);
  TDUnitX.RegisterTestFixture(TDLT4bs3SqlColumnPositionTest);

end.