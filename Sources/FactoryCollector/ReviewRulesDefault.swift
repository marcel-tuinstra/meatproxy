extension ReviewRules {
    /// The rules every Meatproxy starts with, in the format of an export. Empty for now: the set is still to be written,
    /// and until then a reviewer looks for what is wrong in general, as it did before there were rules.
    static let builtInJSON = """
    {
      "format": "meatproxy-review-rules",
      "version": 1,
      "name": "Meatproxy",
      "rules": []
    }
    """
}
