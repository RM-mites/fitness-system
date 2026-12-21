enum FitnessGoal {
  weightLoss(
    'Weight Loss',
    'Focus on gradually reducing body weight while building consistent habits.',
  ),
  muscleBuilding(
    'Muscle Building',
    'Focus on strength training, recovery, and supporting muscle growth.',
  ),
  generalFitness(
    'General Fitness',
    'Build balanced habits for strength, activity, and overall wellbeing.',
  ),
  weightMaintenance(
    'Weight Maintenance',
    'Keep your weight stable while maintaining healthy daily routines.',
  );

  const FitnessGoal(this.label, this.description);
  final String label;
  final String description;
}
