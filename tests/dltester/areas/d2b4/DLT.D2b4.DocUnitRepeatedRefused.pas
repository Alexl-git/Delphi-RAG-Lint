unit DLT.D2b4.DocUnitRepeatedRefused;

/// <summary>document refuses two different --unit values (exit 2, nothing written) and accepts the same one twice (run_doc_unit_repeated_refused.ps1 twin).</summary>
/// <remarks>Twin of tests\autotest\run_doc_unit_repeated_refused.ps1 (6 checks -> 6 tests). Category d2b4.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.D2b4.Util;

type
  /// <summary>Repeated --unit handling (twin of run_doc_unit_repeated_refused.ps1).</summary>
  [TestFixture]
  [Category('d2b4')]
  TDLD2b4DocUnitRepeatedRefusedTest = class
  strict private
    FFx: TD4Fx;
    FIndexExit: Integer;
    FP1: string;
    FP1Exit: Integer;
    FP2Exit: Integer;
    FR1: string;
    FR1Exit: Integer;
    FR2Exit: Integer;
    FSame: Boolean;
  public
    /// <summary>Stages two units and a project, then runs the five document calls.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>P1 one --unit: exit 0, renders an edit.</summary>
    [Test] procedure P1OneUnit;
    /// <summary>P2 same --unit twice: exit 0.</summary>
    [Test] procedure P2SameUnitTwice;
    /// <summary>R1 two different --unit: exit 2.</summary>
    [Test] procedure R1Exit2;
    /// <summary>R1 error names both units.</summary>
    [Test] procedure R1NamesBoth;
    /// <summary>R1 nothing rendered.</summary>
    [Test] procedure R1NothingRendered;
    /// <summary>R2 --apply with two --unit: exit 2, both files byte-identical.</summary>
    [Test] procedure R2ApplyRefused;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.WorkDir,
  DLT.Doc1.Util;

procedure TDLD2b4DocUnitRepeatedRefusedTest.SetupFixture;
begin
  FFx:= TD4.NewFx('unitrep');
  TD4.Put(FFx, 'UA.pas', ['unit UA;', 'interface', 'function AddA(const X, Y: Integer): Integer;', 'implementation',
    'function AddA(const X, Y: Integer): Integer;', 'begin', '  Result := X + Y;', 'end;', 'end.']);
  TD4.Put(FFx, 'UB.pas', ['unit UB;', 'interface', 'function AddB(const X, Y: Integer): Integer;', 'implementation',
    'function AddB(const X, Y: Integer): Integer;', 'begin', '  Result := X + Y;', 'end;', 'end.']);
  TD4.Put(FFx, 'Rp.dpr', ['program Rp;', 'uses', '  UA in ''UA.pas'',', '  UB in ''UB.pas'';', 'begin', 'end.']);
  FIndexExit:= TD4.IndexProject(FFx, 'Rp.dpr');
  var UA: string:= TPath.Combine(FFx.Dir, 'UA.pas');
  var UB: string:= TPath.Combine(FFx.Dir, 'UB.pas');
  FP1:= TD4.Run(FFx, ['document', '--unit', UA, '--db', FFx.Db, '--stubs'], FP1Exit);
  TD4.Run(FFx, ['document', '--unit', UA, '--unit', UA, '--db', FFx.Db, '--stubs'], FP2Exit);
  FR1:= TD4.Run(FFx, ['document', '--unit', UA, '--unit', UB, '--db', FFx.Db, '--stubs'], FR1Exit);
  var AMd5: string:= TD1.Md5(UA);
  var BMd5: string:= TD1.Md5(UB);
  TD4.Run(FFx, ['document', '--unit', UA, '--unit', UB, '--db', FFx.Db, '--stubs', '--apply', '--no-backup'], FR2Exit);
  FSame:= (AMd5 = TD1.Md5(UA)) and (BMd5 = TD1.Md5(UB));
end;

procedure TDLD2b4DocUnitRepeatedRefusedTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FFx.Work);
end;

procedure TDLD2b4DocUnitRepeatedRefusedTest.P1OneUnit;
begin
  Assert.AreEqual(0, FIndexExit, 'fixture index failed');
  Assert.IsTrue((FP1Exit = 0) and TD1.M(FP1, 'insert after line'), 'exit ' + IntToStr(FP1Exit));
end;

procedure TDLD2b4DocUnitRepeatedRefusedTest.P2SameUnitTwice;
begin
  Assert.AreEqual(0, FP2Exit, 'exit');
end;

procedure TDLD2b4DocUnitRepeatedRefusedTest.R1Exit2;
begin
  Assert.AreEqual(2, FR1Exit, 'exit');
end;

procedure TDLD2b4DocUnitRepeatedRefusedTest.R1NamesBoth;
begin
  Assert.IsTrue(TD1.M(FR1, '--unit given more than once') and TD1.M(FR1, 'UA\.pas') and TD1.M(FR1, 'UB\.pas'), FR1);
end;

procedure TDLD2b4DocUnitRepeatedRefusedTest.R1NothingRendered;
begin
  Assert.IsFalse(TD1.M(FR1, 'insert after line'), FR1);
end;

procedure TDLD2b4DocUnitRepeatedRefusedTest.R2ApplyRefused;
begin
  Assert.AreEqual(2, FR2Exit, 'exit');
  Assert.IsTrue(FSame, 'a file changed');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLD2b4DocUnitRepeatedRefusedTest);

end.
