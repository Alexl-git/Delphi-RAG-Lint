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
    /// <summary>Saves with a helper (2.19).</summary>
    /// <exception cref="EInvalidOp">The helper raises it round the old exception.</exception>
    procedure SaveByHelper;
    /// <summary>Saves with the same helper.</summary> // HIT doc-drift
    /// <exception cref="EConvertError">Never.</exception>
    procedure SaveByHelperToo;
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

procedure WriteLine;
begin
  try
    Writeln('x');
  except
    Exception.RaiseOuterException(EInvalidOp.Create('no'));
  end;
end;

procedure TSaver.SaveByHelper; // HIT method-could-be-static
begin
  WriteLine;
end;

procedure TSaver.SaveByHelperToo; // HIT method-could-be-static
begin
  WriteLine;
end;

end.
