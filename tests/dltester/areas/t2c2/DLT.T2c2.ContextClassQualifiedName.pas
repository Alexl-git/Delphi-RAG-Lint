unit DLT.T2c2.ContextClassQualifiedName;

/// <summary>`context --task "modify Class.Member"`: a UNIQUE class-qualified suffix resolves (exit 0, header names the
/// full qualified name, body present); an AMBIGUOUS one still declines (exit 1, "No symbol matched", no Impl
/// slice); generic lists are stripped per segment; the match is segment-aligned, not a substring; unknown
/// members still exit 1.</summary>
/// <remarks>Twin of tests\autotest\run_context_class_qualified_name.ps1 (13 checks -> 13 tests, same
/// expectations; stdout AND stderr are read, as in the runner's `2>&1`). Category t2c2.</remarks>

interface

uses
  DUnitX.TestFramework,
  DLT.Engine;

type
  /// <summary>run_context_class_qualified_name.ps1 twin.</summary>
  [TestFixture]
  [Category('t2c2')]
  TDLT2c2ContextClassQualifiedNameTest = class
  strict private
    FDb: string;
    FDir: string;
    FQual: TDLRunResult;
    FBare: TDLRunResult;
    FCq: TDLRunResult;
    FAmb: TDLRunResult;
    FAmbQual: TDLRunResult;
    FCls: TDLRunResult;
    FGen: TDLRunResult;
    FSub: TDLRunResult;
    FNone: TDLRunResult;
    function Bundle(const pTask: string): TDLRunResult;
    function Brief(const pRun: TDLRunResult): string;
  public
    /// <summary>Writes and indexes the two-unit fixture and builds every bundle.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>V the fixture index was built.</summary>
    [Test] procedure IndexBuilt;
    /// <summary>P1 POSITIVE CONTROL the unit-qualified name produces an Impl slice with the body.</summary>
    [Test] procedure UnitQualifiedHasBody;
    /// <summary>P2 POSITIVE CONTROL the bare name still resolves.</summary>
    [Test] procedure BareNameStillResolves;
    /// <summary>T1 a unique Class.Member suffix resolves (exit 0, no "No symbol matched").</summary>
    [Test] procedure UniqueSuffixResolves;
    /// <summary>T1b the header names the resolved qualified name.</summary>
    [Test] procedure HeaderNamesResolvedName;
    /// <summary>T1c the class-qualified bundle carries the routine body.</summary>
    [Test] procedure SuffixBundleCarriesBody;
    /// <summary>T2 an ambiguous Class.Member still declines with exit 1.</summary>
    [Test] procedure AmbiguousSuffixDeclines;
    /// <summary>T2b and emits no Impl slice.</summary>
    [Test] procedure AmbiguousSuffixNoImplSlice;
    /// <summary>T2c CONTROL the same member resolves once the unit disambiguates it.</summary>
    [Test] procedure UnitDisambiguates;
    /// <summary>T3 CONTROL a bare unique class name still resolves under the bare-name rule.</summary>
    [Test] procedure BareClassNameResolves;
    /// <summary>T4 a Class&lt;T&gt;.Member suffix resolves to the bare-named stored symbol.</summary>
    [Test] procedure GenericSuffixResolves;
    /// <summary>T5 a textual suffix that is NOT segment-aligned does not resolve.</summary>
    [Test] procedure NonAlignedSuffixDoesNotResolve;
    /// <summary>T6 CONTROL an unknown Class.Member still exits 1 with the "No symbol matched" line.</summary>
    [Test] procedure UnknownMemberExitsOne;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T2c2.Common;

const
  UA_TEXT = '''
    unit uA;

    interface

    type
      TWorker = class(TObject)
      public
        function UniqueMethod(const AMask: string): Integer;
      end;

      TTwin = class(TObject)
      public
        function Shared: Integer;
      end;

      TBox<T> = class(TObject)
      public
        procedure Put(const AItem: T);
      end;

    implementation

    function TWorker.UniqueMethod(const AMask: string): Integer;
    var
      Scratch: Integer;
    begin
      Scratch := Length(AMask);
      if Scratch > 3 then
        Scratch := Scratch * 2;
      Result := Scratch;
    end;

    function TTwin.Shared: Integer;
    begin
      Result := 1;
    end;

    procedure TBox<T>.Put(const AItem: T);
    var
      Marker: Integer;
    begin
      Marker := 7;
      if Marker > 0 then
        Marker := Marker - 1;
    end;

    end.
    ''';
  UB_TEXT = '''
    unit uB;

    interface

    type
      TTwin = class(TObject)
      public
        function Shared: Integer;
      end;

    implementation

    function TTwin.Shared: Integer;
    begin
      Result := 2;
    end;

    end.
    ''';

function TDLT2c2ContextClassQualifiedNameTest.Bundle(const pTask: string): TDLRunResult;
begin
  Result:= TC2.Ctx(FDb, pTask, [], FDir);
end;

function TDLT2c2ContextClassQualifiedNameTest.Brief(const pRun: TDLRunResult): string;
begin
  Result:= 'exit=' + pRun.ExitCode.ToString + ': ' + TC2.Head(TC2.Flat(pRun.Both));
end;

procedure TDLT2c2ContextClassQualifiedNameTest.SetupFixture;
begin
  var Src: string;
  FDir:= TC2.NewDir('ContextClassQualifiedName', Src);
  TC2.Put(Src, 'uA.pas', UA_TEXT);
  TC2.Put(Src, 'uB.pas', UB_TEXT);
  FDb:= TPath.Combine(FDir, 'fx.sqlite');
  TC2.Index(Src, FDb, FDir);
  FQual:= Bundle('modify uA.TWorker.UniqueMethod');
  FBare:= Bundle('modify UniqueMethod');
  FCq:= Bundle('modify TWorker.UniqueMethod');
  FAmb:= Bundle('modify TTwin.Shared');
  FAmbQual:= Bundle('modify uB.TTwin.Shared');
  FCls:= Bundle('modify TWorker');
  FGen:= Bundle('modify TBox<T>.Put');
  FSub:= Bundle('modify orker.UniqueMethod');
  FNone:= Bundle('modify TWorker.NoSuchMember');
end;

procedure TDLT2c2ContextClassQualifiedNameTest.IndexBuilt;
begin
  Assert.IsTrue(TFile.Exists(FDb), FDb);
end;

procedure TDLT2c2ContextClassQualifiedNameTest.UnitQualifiedHasBody;
begin
  Assert.IsTrue(TC2.Has(FQual.Both, '## Impl slice') and TC2.Has(FQual.Both, 'Scratch'), 'got ' + FQual.Both.Length.ToString + ' bytes');
end;

procedure TDLT2c2ContextClassQualifiedNameTest.BareNameStillResolves;
begin
  Assert.IsTrue(TC2.Has(FBare.Both, 'uA\.TWorker\.UniqueMethod') and TC2.Has(FBare.Both, 'Scratch'), 'the bare-name fallback is broken');
end;

procedure TDLT2c2ContextClassQualifiedNameTest.UniqueSuffixResolves;
begin
  Assert.IsTrue((FCq.ExitCode = 0) and not TC2.Has(FCq.Both, 'No symbol matched'), Brief(FCq));
end;

procedure TDLT2c2ContextClassQualifiedNameTest.HeaderNamesResolvedName;
begin
  Assert.IsTrue(TC2.Has(FCq.Both, '# Context bundle: modify uA\.TWorker\.UniqueMethod'), 'the header does not say which symbol was chosen');
end;

procedure TDLT2c2ContextClassQualifiedNameTest.SuffixBundleCarriesBody;
begin
  Assert.IsTrue(TC2.Has(FCq.Both, 'Scratch'), 'resolved but the body is missing');
end;

procedure TDLT2c2ContextClassQualifiedNameTest.AmbiguousSuffixDeclines;
begin
  Assert.IsTrue((FAmb.ExitCode = 1) and TC2.Has(FAmb.Both, 'No symbol matched: TTwin\.Shared'), Brief(FAmb));
end;

procedure TDLT2c2ContextClassQualifiedNameTest.AmbiguousSuffixNoImplSlice;
begin
  Assert.IsFalse(TC2.Has(FAmb.Both, '## Impl slice'), 'an ambiguous Class.Member now picks one symbol and emits its body');
end;

procedure TDLT2c2ContextClassQualifiedNameTest.UnitDisambiguates;
begin
  Assert.IsTrue((FAmbQual.ExitCode = 0) and TC2.Has(FAmbQual.Both, 'uB\.TTwin\.Shared'), 'exit=' + FAmbQual.ExitCode.ToString);
end;

procedure TDLT2c2ContextClassQualifiedNameTest.BareClassNameResolves;
begin
  Assert.IsTrue((FCls.ExitCode = 0) and TC2.Has(FCls.Both, 'uA\.TWorker'), 'exit=' + FCls.ExitCode.ToString);
end;

procedure TDLT2c2ContextClassQualifiedNameTest.GenericSuffixResolves;
begin
  Assert.IsTrue((FGen.ExitCode = 0) and TC2.Has(FGen.Both, 'uA\.TBox\.Put') and TC2.Has(FGen.Both, 'Marker'), Brief(FGen));
end;

procedure TDLT2c2ContextClassQualifiedNameTest.NonAlignedSuffixDoesNotResolve;
begin
  Assert.IsTrue((FSub.ExitCode = 1) and TC2.Has(FSub.Both, 'No symbol matched: orker\.UniqueMethod'),
    'exit=' + FSub.ExitCode.ToString + ': a substring match would hand back uA.TWorker.UniqueMethod for a name nobody typed');
end;

procedure TDLT2c2ContextClassQualifiedNameTest.UnknownMemberExitsOne;
begin
  Assert.IsTrue((FNone.ExitCode = 1) and TC2.Has(FNone.Both, 'No symbol matched: TWorker\.NoSuchMember'), 'exit=' + FNone.ExitCode.ToString);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2c2ContextClassQualifiedNameTest);

end.
