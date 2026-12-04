unit DLT.T2e1.DocumentQnameAllOverloads;

/// <summary>`document --qname uOv.Fmt --apply` documents EVERY overload that carries the name, with its own params, and a second run is a no-op.</summary>
/// <remarks>Twin of testsautotest${s.runner}.ps1 (5 Checks -> 5 tests).  A stateful scenario runs once in SetupFixture; each test asserts one named outcome. Category t2e1.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.T2e1.Common;

type
  /// <summary>run_document_qname_all_overloads.ps1 twin.</summary>
  [TestFixture]
  [Category('t2e1')]
  TDLT2eDocumentQnameAllOverloadsTest = class
  strict private
    FWork: string;
    FO: TT2eOutcomes;
  public
    /// <summary>Runs the scenario once and records every outcome.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Frees the table and drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>P1 control: overload 1 is documented.</summary>
    [Test] procedure Overload1Documented;
    /// <summary>T1: overload 2 is documented by the same --qname run.</summary>
    [Test] procedure Overload2Documented;
    /// <summary>T2: overload 2 gets its own params N and R.</summary>
    [Test] procedure Overload2HasParams;
    /// <summary>T3: the run exits 0.</summary>
    [Test] procedure RunExitsZero;
    /// <summary>T4: a second --qname run changes nothing.</summary>
    [Test] procedure SecondRunIdempotent;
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

procedure TDLT2eDocumentQnameAllOverloadsTest.SetupFixture;
begin
  FO:= TT2eOutcomes.Create;
  FWork:= TDLWorkDir.New('docovl');
  var U: string:= TPath.Combine(FWork, 'uOv.pas');
  TT2e.Put(U, '''
    unit uOv;

    interface

    function Fmt(const S: string): string; overload;
    function Fmt(const S: string; N: Integer; out R: string): string; overload;

    implementation

    function Fmt(const S: string): string;
    begin
      Result:= S;
    end;

    function Fmt(const S: string; N: Integer; out R: string): string;
    begin
      R:= '';
      Result:= Copy(S, 1, N);
    end;

    end.
    ''');
  var Db: string:= TPath.Combine(FWork, 'fx.sqlite');
  TT2e.Idx(FWork, Db);
  var Run: TDLRunResult:= TT2e.Eng(['document', '--qname', 'uOv.Fmt', '--db', Db, '--apply', '--no-backup'], FWork);
  var Txt: string:= TFile.ReadAllText(U);
  FO.Rec('Overload1Documented', Txt.Contains('Overload 1 of 2'), 'exit ' + IntToStr(Run.ExitCode) + ': ' + Run.Both);
  FO.Rec('Overload2Documented', Txt.Contains('Overload 2 of 2'), 'only the first overload got a block');
  FO.Rec('Overload2HasParams', Txt.Contains('name="N"') and Txt.Contains('name="R"'), 'no param for N/R');
  FO.Rec('RunExitsZero', Run.ExitCode = 0, Run.Both);
  TT2e.Idx(FWork, Db);
  var Before: string:= TFile.ReadAllText(U);
  TT2e.Eng(['document', '--qname', 'uOv.Fmt', '--db', Db, '--apply', '--no-backup'], FWork);
  FO.Rec('SecondRunIdempotent', TFile.ReadAllText(U) = Before, 'second run rewrote the file');
end;

procedure TDLT2eDocumentQnameAllOverloadsTest.TearDownFixture;
begin
  FO.Free;
  TDLWorkDir.Drop(FWork);
end;

procedure TDLT2eDocumentQnameAllOverloadsTest.Overload1Documented;
begin
  FO.Expect('Overload1Documented');
end;

procedure TDLT2eDocumentQnameAllOverloadsTest.Overload2Documented;
begin
  FO.Expect('Overload2Documented');
end;

procedure TDLT2eDocumentQnameAllOverloadsTest.Overload2HasParams;
begin
  FO.Expect('Overload2HasParams');
end;

procedure TDLT2eDocumentQnameAllOverloadsTest.RunExitsZero;
begin
  FO.Expect('RunExitsZero');
end;

procedure TDLT2eDocumentQnameAllOverloadsTest.SecondRunIdempotent;
begin
  FO.Expect('SecondRunIdempotent');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2eDocumentQnameAllOverloadsTest);

end.
