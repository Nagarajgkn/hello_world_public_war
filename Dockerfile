FROM tomcat:10.1-jdk17-temurin

# Remove default webapps if you want your WAR served at /
RUN rm -rf /usr/local/tomcat/webapps/*

# Copy the built WAR into Tomcat webapps
COPY webapp-*.war /usr/local/tomcat/webapps/ROOT.war

EXPOSE 8080
CMD ["catalina.sh", "run"]
