unit DLT.T2c2.ContextBareNameBody;

/// <summary>`context --task "modify Name"`: a bare name that RESOLVES (unique in the index) produces the same
/// Impl slice body as the qualified name; a bare name declared in two units stays AMBIGUOUS and emits no
/// body (a confidently-wrong bundle is worse than an empty one).</summary>
/// <remarks>Twin of tests\autotest\run_context_bare_name_body.ps1 (7 checks -> 7 tests, same expectations;
/// the in-process Run takes the task as one argument, so the Start-Process quoting trap the runner
/// documents cannot occur). Category t2c2.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>run_context_bare_name_body.ps1 twin.</summary>
  [TestFixture]
  [Category('t2c2')]
  TDLT2c2ContextBareNameBodyTest = class
  strict private
    FDb: string;
    FQual: string;
    FBare: string;
    FAmbig: string;
  public
    /// <summary>Writes and indexes the two-unit fixture and builds the three bundles.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>V the fixture index was built.</summary>
    [Test] procedure IndexBuilt;
    /// <summary>P1 POSITIVE CONTROL the qualified name produces an Impl slice.</summary>
    [Test] procedure QualifiedHasImplSlice;
    /// <summary>P2 POSITIVE CONTROL the qualified bundle contains the routine body.</summary>
    [Test] procedure QualifiedHasBody;
    /// <summary>T1 a resolving bare name produces an Impl slice.</summary>
    [Test] procedure BareHasImplSlice;
    /// <summary>T2 the bare bundle carries the same routine body.</summary>
    [Test] procedure BareHasBody;
    /// <summary>T2b the bare bundle still reports the resolved qualified name in its header.</summary>
    [Test] procedure BareHeaderNamesResolvedSymbol;
    /// <summary>T3 an ambiguous bare name still resolves to nothing (no Impl slice).</summary>
    [Test] procedure AmbiguousBareHasNoImplSlice;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.T2c2.Common;

const
  UONE_TEXT = '''
    unit uOne;

    interface

    type
      TWorker = class(TObject)
      public
        function UniqueOnlyRoutine(const AMask: string): Integer;
        function TwinRoutine: Integer;
      end;

    implementation

    function TWorker.UniqueOnlyRoutine(const AMask: string): Integer;
    var
      Scratch: Integer;
    begin
      Scratch := Length(AMask);
      if Scratch > 3 then
        Scratch := Scratch * 2;
      Result := Scratch;
    end;

    function TWorker.TwinRoutine: Integer;
    begin
      Result := 1;
    end;

    end.
    ''';
  UTWO_TEXT = '''
    unit uTwo;

    interface

    type
      TOther = class(TObject)
      public
        function TwinRoutine: Integer;
        procedure CallIt;
      end;

    implementation

    uses
      uOne;

    function TOther.TwinRoutine: Integer;
    begin
      Result := 2;
    end;

    procedure TOther.CallIt;
    var
      W: TWorker;
    begin
      W := TWorker.Create;
      W.UniqueOnlyRoutine('abcd');
    end;

    end.
    ''';

procedure TDLT2c2ContextBareNameBodyTest.SetupFixture;
begin
  var Src: string;
  var Dir: string:= TC2.NewDir('ContextBareNameBody', Src);
  TC2.Put(Src, 'uOne.pas', UONE_TEXT);
  TC2.Put(Src, 'uTwo.pas', UTWO_TEXT);
  FDb:= TPath.Combine(Dir, 'fx.sqlite');
  TC2.Index(Src, FDb, Dir);
  FQual:= TC2.Ctx(FDb, 'modify uOne.TWorker.UniqueOnlyRoutine', [], Dir).StdOut;
  FBare:= TC2.Ctx(FDb, 'modify UniqueOnlyRoutine', [], Dir).StdOut;
  FAmbig:= TC2.Ctx(FDb, 'modify TwinRoutine', [], Dir).StdOut;
end;

procedure TDLT2c2ContextBareNameBodyTest.IndexBuilt;
begin
  Assert.IsTrue(TFile.Exists(FDb), FDb);
end;

procedure TDLT2c2ContextBareNameBodyTest.QualifiedHasImplSlice;
begin
  Assert.IsTrue(TC2.Has(FQual, '## Impl slice'), 'the qualified bundle has no body either: ' + FQual.Length.ToString + ' bytes');
end;

procedure TDLT2c2ContextBareNameBodyTest.QualifiedHasBody;
begin
  Assert.IsTrue(TC2.Has(FQual, 'Scratch'), 'the Impl slice is present but empty');
end;

procedure TDLT2c2ContextBareNameBodyTest.BareHasImplSlice;
begin
  Assert.IsTrue(TC2.Has(FBare, '## Impl slice'), 'bare bundle is ' + FBare.Length.ToString + ' bytes with no body');
end;

procedure TDLT2c2ContextBareNameBodyTest.BareHasBody;
begin
  Assert.IsTrue(TC2.Has(FBare, 'Scratch'), 'the bare bundle resolved the symbol but omitted the body');
end;

procedure TDLT2c2ContextBareNameBodyTest.BareHeaderNamesResolvedSymbol;
begin
  Assert.IsTrue(TC2.Has(FBare, 'uOne\.TWorker\.UniqueOnlyRoutine'), 'the header stopped naming which symbol was chosen');
end;

procedure TDLT2c2ContextBareNameBodyTest.AmbiguousBareHasNoImplSlice;
begin
  Assert.IsFalse(TC2.Has(FAmbig, '## Impl slice'), 'an ambiguous bare name now picks one symbol and emits its body');
end;

initialization
  TDUnitX.RegisterTestFixture(TDLT2c2ContextBareNameBodyTest);

end.
