unit uMicStreamTypes;

{ Written once by drag-lint (repo gen-orm / gen-dataservice --base-units on) and kept when it exists: change it freely.
  The outcome of writing an object to a stream or reading it. }

interface

type
  /// <summary>The outcome of one WriteTo or ReadFrom.</summary>
  TMicStreamResult = record
    /// <summary>True when the whole object was written or read.</summary>
    Ok: Boolean;
    /// <summary>What went wrong; '' when Ok.</summary>
    Msg: string;
    /// <summary>The outcome of a call that worked.</summary>
    /// <returns>Ok = True, no message.</returns>
    class function Success: TMicStreamResult; static;
    /// <summary>The outcome of a call that did not work.</summary>
    /// <param name="pMsg">What went wrong.</param>
    /// <returns>Ok = False with the message.</returns>
    class function Failure(const pMsg: string): TMicStreamResult; static;
  end;

implementation

class function TMicStreamResult.Success: TMicStreamResult;
begin
  Result.Ok:= True;
  Result.Msg:= '';
end;

class function TMicStreamResult.Failure(const pMsg: string): TMicStreamResult;
begin
  Result.Ok:= False;
  Result.Msg:= pMsg;
end;

end.
