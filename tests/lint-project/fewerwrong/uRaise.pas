unit uRaise;

{ 2.16: Exception.RaiseOuterException(ENew.Create(..)) raises ENew. }

interface

type
  /// <summary>Saves things.</summary>
  TSaver = class
  public
    /// <summary>Saves.</summary>
    /// <exception cref="EInvalidOp">It did not work.</exception>
    procedure Save;
    /// <summary>Saves the other way.</summary> // HIT doc-drift
    /// <exception cref="EConvertError">Never.</exception>
    procedure SaveOther;
  end;

implementation

uses
  uErrors;

procedure TSaver.Save; // HIT method-could-be-static
begin
  try
    Writeln('x');
  except
    Exception.RaiseOuterException(EInvalidOp.Create('no'));
  end;
end;

procedure TSaver.SaveOther; // HIT method-could-be-static
begin
  try
    Writeln('x');
  except
    Exception.RaiseOuterException(EInvalidOp.Create('no'));
  end;
end;

end.
