class CourseItem {
  final String title;
  final String csvPath;

  CourseItem(this.title, this.csvPath);
}

final majorCourses = [
  CourseItem('Home Management', 'assets/major/HOME_MANAGEMENT.csv'),
  CourseItem('Food Science and Nutrition', 'assets/major/FOOD_SCIENCE_AND_NUTRITION.csv'),
  CourseItem('Food Service Management', 'assets/major/SCHOOL_FOOD_SERVICE_MANAGEMENT.csv'),
  CourseItem('Family Life and Child Development', 'assets/major/FAMILY_LIFE_AND_CHILD_DEVELOPMENT.csv'),
  CourseItem('Clothing Construction and Design', 'assets/major/CLOTHING_CONSTRUCTION_DESIGN.csv'),
  CourseItem('Arts and Crafts', 'assets/major/ARTS_AND_CRAFTS.csv'),
];

final exploratoryCourses = [
  CourseItem('Home Economics Literacy', 'assets/exploratory/HE_LITERACY.csv'),
  CourseItem('Family and Consumer Life Skills', 'assets/exploratory/FAMILY_AND_CONSUMER_LIFE_SKILLS.csv'),
  CourseItem('Entrepreneurship', 'assets/exploratory/entrepreneur.csv'),
];
