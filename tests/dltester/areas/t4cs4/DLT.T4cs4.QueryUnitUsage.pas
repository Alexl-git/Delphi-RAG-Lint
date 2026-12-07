unit DLT.T4cs4.QueryUnitUsage;

/// <summary>Twin of run_query_unit_usage.ps1: `query unit-usage --in &lt;file&gt; --unit uLib` answers which of the unit's EXPORTS a file references: the LIVE arm (uUser uses TThing and DoIt), the DEAD arm (uDead uses uLib and references nothing) and the PROSE arm (uProse names TThing and DoIt only in a comment and a string literal, so it stays dead).</summary>
/// <remarks>6 runner checks -> 6 tests, 1:1. The verb prints "N of M exports"; the twin reads those two numbers from stdout as the runner does. Spawned engine. Category t4cs4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2c4.Common;

type
  /// <summary>run_query_unit_usage.ps1 twin.</summary>
  [TestFixture]
  [Category('t4cs4')]
  TDLT4cs4QueryUnitUsageTest = class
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
    procedure T1UnitUsageCheck(const pId: string);
  end;

implementation

uses
  System.SysUtils,
  System.RegularExpressions,
  DLT.Process,
  DLT.T3s1.Common;

const
  ID_INDEX = 'index exits 0';
  ID_TOTAL = 'uLib exports were discovered at all (total > 1)';
  ID_LIVE = 'uUser references at least one uLib export';
  ID_DEAD = 'uDead references NONE of uLib''s exports';
  ID_SAME = 'and it saw the same export surface';
  ID_PROSE = 'a name in a COMMENT or STRING LITERAL is NOT a reference';

type
  /// <summary>The "N of M exports" numbers of one run; -1 twice when the line is missing.</summary>
  TS4Usage = record
    Used, Total: Integer;
    Raw: string;
  end;

function UsageCount(pFx: TC4Fx; const pDb, pFile: string): TS4Usage;
begin
  Result.Raw:= TT3.Go(pFx, ['query', 'unit-usage', '--in', pFx.P(pFile), '--unit', 'uLib', '--db', pDb]).StdOut;
  var M: TMatch:= TRegEx.Match(Result.Raw, '(\d+)\s+of\s+(\d+)\s+export', [roIgnoreCase]);
  Result.Used:= (if M.Success then StrToInt(M.Groups[1].Value) else -1);
  Result.Total:= (if M.Success then StrToInt(M.Groups[2].Value) else -1);
end;

procedure TDLT4cs4QueryUnitUsageTest.SetupFixture;
begin
  FRec:= TC4Rec.Create;
  var Fx: TC4Fx:= TC4Fx.Create('t4cs4unitusage');
  try
    Fx.Put('uLib.pas', '''
      unit uLib;
      interface
      type
        TThing = class
        public
          procedure Poke;
        end;
      procedure DoIt;
      implementation
      procedure TThing.Poke;
      begin
      end;
      procedure DoIt;
      begin
      end;
      end.
      ''');
    Fx.Put('uUser.pas', '''
      unit uUser;
      interface
      uses
        uLib;
      procedure Go;
      implementation
      procedure Go;
      var
        T: TThing;
      begin
        T := TThing.Create;
        T.Poke;
        T.Free;
        DoIt;
      end;
      end.
      ''');
    Fx.Put('uDead.pas', '''
      unit uDead;
      interface
      uses
        uLib;
      procedure Idle;
      implementation
      procedure Idle;
      var
        N: Integer;
      begin
        N := 1;
        Inc(N);
      end;
      end.
      ''');
    Fx.Put('uProse.pas', '''
      unit uProse;
      interface
      uses
        uLib;
      procedure Talk;
      implementation
      procedure Talk;
      var
        S: string;
      begin
        // TThing used to be created here, and DoIt was called after it.
        S := 'TThing and DoIt appear only in this string literal';
        Writeln(S);
      end;
      end.
      ''');
    var Db: string:= Fx.P('uu.sqlite');
    var Ix: TDLProcResult:= TT3.Go(Fx, ['index', Fx.Work, '--db', Db]);
    FRec.Add(ID_INDEX, Ix.ExitCode = 0, 'exit ' + IntToStr(Ix.ExitCode));
    var Live: TS4Usage:= UsageCount(Fx, Db, 'uUser.pas');
    FRec.Add(ID_TOTAL, Live.Total > 1, 'total=' + IntToStr(Live.Total));
    FRec.Add(ID_LIVE, Live.Used >= 1, 'used=' + IntToStr(Live.Used) + ' of ' + IntToStr(Live.Total));
    var Dead: TS4Usage:= UsageCount(Fx, Db, 'uDead.pas');
    FRec.Add(ID_DEAD, Dead.Used = 0, 'used=' + IntToStr(Dead.Used) + ' of ' + IntToStr(Dead.Total));
    FRec.Add(ID_SAME, Dead.Total = Live.Total, 'dead total=' + IntToStr(Dead.Total) + ' live total=' + IntToStr(Live.Total));
    var Prose: TS4Usage:= UsageCount(Fx, Db, 'uProse.pas');
    FRec.Add(ID_PROSE, Prose.Used = 0, 'used=' + IntToStr(Prose.Used) + ' of ' + IntToStr(Prose.Total) + '; raw=' + Prose.Raw);
  finally
    Fx.Free;
  end;
end;

procedure TDLT4cs4QueryUnitUsageTest.TearDownFixture;
begin
  FRec.Free;
end;

procedure TDLT4cs4QueryUnitUsageTest.T1UnitUsageCheck(const pId: string);
begin
  FRec.AssertCheck(pId);
end;

initialization
  TC4Registry.Add('T1UnitUsageCheck', [ID_INDEX, ID_TOTAL, ID_LIVE, ID_DEAD, ID_SAME, ID_PROSE]);
  TDUnitX.RegisterTestFixture(TDLT4cs4QueryUnitUsageTest);

end.
