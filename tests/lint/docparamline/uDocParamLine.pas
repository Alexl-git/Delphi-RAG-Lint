unit uDocParamLine;

// Fixture of doc-param-not-in-signature: the finding anchors on the stale <param> tag, not on <summary>.

interface

type
  TWorker = class
  public
    /// <summary>Runs the job.</summary>
    /// <remarks>A remark between the summary and the
    /// stale tag, so the two lines differ.</remarks>
    /// <param name="AGone">A parameter the routine no longer takes.</param>
    procedure Run;
    /// <summary>Stops the job.</summary>
    /// <param name="AForce">Kept: the signature still has it.</param>
    procedure Stop(AForce: Boolean);
  end;

implementation

procedure TWorker.Run;
begin
end;

procedure TWorker.Stop(AForce: Boolean);
begin
end;

end.