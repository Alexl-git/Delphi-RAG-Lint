unit DLT.V169TriageFix.Context;

/// <summary>1.69 TRIAGE-FIX P1026-E10: `context --task "modify T.Create"` lists the call sites of that constructor.
/// An `inherited Create` inside the constructor of the SAME type calls the ANCESTOR's Create (TObject.Create here),
/// never the target, so it is not listed as a [name-only] caller; an `inherited Create` in a DESCENDANT's constructor
/// is a resolved call of the target and stays listed.</summary>
/// <remarks>One 1-unit fixture indexed once (in-process engine, --library-db none). Category v169triagefix.</remarks>

interface

uses
  DUnitX.TestFramework;

type
  /// <summary>Caller-list tests.</summary>
  [TestFixture]
  [Category('v169triagefix')]
  TDLV169TriageFixContextTest = class
  strict private
    FWork: string;
    FCallers: string;
  public
    /// <summary>Writes and indexes the fixture, captures the callers section.</summary>
    [SetupFixture] procedure SetupFixture;
    /// <summary>Drops the scratch folder.</summary>
    [TearDownFixture] procedure TearDownFixture;
    /// <summary>Positive control: the real call site (TUser.Make, line 36) is listed.</summary>
    [Test] procedure RealCallSiteListed;
    /// <summary>The descendant's resolved `inherited Create` (line 29) is listed.</summary>
    [Test] procedure DescendantInheritedCreateListed;
    /// <summary>TObjA.Create's own `inherited Create` (line 24, a call of TObject.Create) is NOT listed.</summary>
    [Test] procedure OwnInheritedCreateNotListed;
  end;

implementation

uses
  System.SysUtils,
  System.IOUtils,
  DLT.Engine,
  DLT.WorkDir;

procedure TDLV169TriageFixContextTest.SetupFixture;
begin
  FWork:= TDLWorkDir.New('v169-triagefix-ctx');
  var Src: string:= TPath.Combine(FWork, 'src');
  TDirectory.CreateDirectory(Src);
  TDLWorkDir.WriteAsciiCrlf(TPath.Combine(Src, 'uobj.pas'), '''
      unit uobj;

      interface

      type
        TObjA = class
        public
          constructor Create;
        end;

        TObjB = class(TObjA)
        public
          constructor Create;
        end;

        TUser = class
          procedure Make;
        end;

      implementation

      constructor TObjA.Create;
      begin
        inherited Create;
      end;

      constructor TObjB.Create;
      begin
        inherited Create;
      end;

      procedure TUser.Make;
      var
        A: TObjA;
      begin
        A:= TObjA.Create;
      end;

      end.
      ''');
  var Db: string:= TPath.Combine(FWork, 'fx.sqlite');
  TDLEngine.Run(['index', Src, '--db', Db, '--library-db', 'none', '--quiet'], FWork);
  var R: TDLRunResult:= TDLEngine.Run(['context', '--task', 'modify uobj.TObjA.Create', '--db', Db,
    '--format', 'markdown'], FWork);
  var P: Integer:= R.StdOut.IndexOf('## Callers');
  Assert.IsTrue(P >= 0, 'the bundle has a Callers section: ' + R.StdErr);
  FCallers:= R.StdOut.Substring(P);
  var Q: Integer:= FCallers.IndexOf(#10 + '## ', 3);  // dl:ok magic-literal@b7bb -- REVIEWED 2026-12-15 v169 INT-ROLL6: fixture size or expected value of this test
  if Q > 0 then FCallers:= FCallers.Substring(0, Q);
end;

procedure TDLV169TriageFixContextTest.TearDownFixture;
begin
  TDLWorkDir.Drop(FWork);
end;

procedure TDLV169TriageFixContextTest.RealCallSiteListed;
begin
  Assert.IsTrue(FCallers.Contains('uobj.pas:36:'), 'TUser.Make call site listed: ' + FCallers);
end;

procedure TDLV169TriageFixContextTest.DescendantInheritedCreateListed;
begin
  Assert.IsTrue(FCallers.Contains('uobj.pas:29:'), 'TObjB.Create inherited call listed: ' + FCallers);
end;

procedure TDLV169TriageFixContextTest.OwnInheritedCreateNotListed;
begin
  Assert.IsFalse(FCallers.Contains('uobj.pas:24:'), 'TObjA.Create inherited call (TObject.Create) not listed: ' + FCallers);
end;

initialization
  TDUnitX.RegisterTestFixture(TDLV169TriageFixContextTest);

end.
